import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:learner_ui/voice.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record_platform_interface/record_platform_interface.dart';

import 'app_speech.dart';
import 'sherpa.dart';
import 'speech_model.dart';

/// Speech on Windows and Linux. The words are written down on the computer
/// itself, so [write] is not used. A Mac has its own (macos/Runner).
VoiceHost? deviceSpeech(WriteDown write) {
  if (!Platform.isWindows && !Platform.isLinux) return null;
  final recognizer = LocalRecognizer(SpeechModel.fluidSpeechPro);
  return AppSpeech(
    online: false,
    microphone: ComputerMicrophone(),
    voice: Platform.isWindows ? _WindowsVoice() : _LinuxVoice(),
    prepare: recognizer.prepare,
    giveUp: recognizer.giveUp,
    size: recognizer.model.size,
    write: (wav, _) => recognizer.write(wav),
    // Each piece is recognized again from its start, which takes real work.
    pace: const Duration(milliseconds: 900),
  );
}

/// The speech model, in an isolate of its own so that the app keeps moving. It
/// takes almost three gigabytes of memory, so it leaves when nobody has spoken for a
/// while.
class LocalRecognizer {
  LocalRecognizer(this.model, {this.folder, this.libraries});

  final SpeechModel model;

  /// Where the model is kept, or a folder of the app when null.
  final Directory? folder;
  final String? libraries;

  static const _rest = Duration(minutes: 10);

  Future<_Worker>? _worker;
  Timer? _leaving;

  /// The download that nobody waits for any more, until it has let go of its
  /// files.
  Future<void> _ending = Future.value();

  /// Completed to stop the download that is going on.
  Completer<void>? _download;

  /// Completes once speech can be recognized. The first time that downloads
  /// the model, while [progress] hears which part is here.
  Future<void> prepare(void Function(double part) progress) async {
    final worker = _worker ??= _start(progress);
    void forget() {
      if (identical(_worker, worker)) _worker = null;
    }

    try {
      await worker;
    } on ModelFailure catch (failure) {
      forget();
      throw PlatformException(code: 'voice', message: failure.message);
    } catch (error) {
      debugPrint('Speech recognition did not start: $error');
      forget();
      throw PlatformException(
        code: 'voice',
        message:
            'Speech recognition couldn’t start. Try again or type your '
            'answer.',
      );
    }
    _stay();
  }

  /// Stops a download. What has arrived stays, so the next one is shorter.
  void giveUp() {
    final download = _download;
    if (download == null) return;
    download.complete();
    _download = null;
    _ending = _worker!.then((_) {}, onError: (_) {});
    _worker = null;
  }

  Future<_Worker> _start(void Function(double part) progress) async {
    final download = _download = Completer();
    await _ending;
    final folder =
        this.folder ??
        Directory(
          [
            (await getApplicationSupportDirectory()).path,
            'voice',
            'fluid-speech-pro-onnx',
          ].join(Platform.pathSeparator),
        );
    try {
      if (!download.isCompleted) {
        await model.install(folder, (part) {
          if (!download.isCompleted) progress(part);
        }, unwanted: download.future);
      }
      if (download.isCompleted) throw ModelFailure.stopped;
    } finally {
      if (identical(_download, download)) _download = null;
    }
    return _Worker.start(folder.path, libraries, ended: () => _worker = null);
  }

  /// Prepares again when the model left, as it does during a long silence with
  /// the microphone on.
  Future<String> write(Uint8List wav) async {
    await prepare((_) {});
    final worker = await _worker;
    if (worker == null) throw const _Closed();
    return worker.write(wav);
  }

  void _stay() {
    _leaving?.cancel();
    _leaving = Timer(_rest, close);
  }

  void close() {
    _leaving?.cancel();
    final worker = _worker;
    _worker = null;
    unawaited(worker?.then((worker) => worker.close(), onError: (_) {}));
  }
}

class _Closed implements Exception {
  const _Closed();
}

class _Worker {
  _Worker(this._to, this._answers);

  final SendPort _to;
  final ReceivePort _answers;
  final _waiting = <int, Completer<String>>{};
  int _last = 0;

  static Future<_Worker> start(
    String model,
    String? libraries, {
    required VoidCallback ended,
  }) async {
    final answers = ReceivePort();
    await Isolate.spawn(_work, (
      answers.sendPort,
      model,
      libraries,
    ), onExit: answers.sendPort);
    final ready = Completer<_Worker>();
    late final _Worker worker;
    answers.listen((message) {
      switch (message) {
        case final SendPort to:
          worker = _Worker(to, answers);
          ready.complete(worker);
        case (final int id, final String text):
          worker._waiting.remove(id)?.complete(text);
        case (final int id, null):
          worker._waiting
              .remove(id)
              ?.completeError(
                const FormatException('Speech could not be recognized'),
              );
        // It ended by itself, before or after it was ready.
        default:
          if (ready.isCompleted) {
            ended();
            worker._end();
          } else {
            answers.close();
            ready.completeError(StateError('$message'));
          }
      }
    });
    return ready.future;
  }

  Future<String> write(Uint8List wav) {
    final id = ++_last;
    final answer = _waiting[id] = Completer<String>();
    _to.send((id, TransferableTypedData.fromList([wav])));
    return answer.future;
  }

  /// Lets the engine give its memory back, which ending the isolate would not.
  void close() {
    _to.send(null);
    _end();
  }

  void _end() {
    for (final waiting in _waiting.values) {
      waiting.completeError(const _Closed());
    }
    _waiting.clear();
    _answers.close();
  }

  static void _work((SendPort, String, String?) from) {
    final (to, model, libraries) = from;
    final Sherpa engine;
    try {
      engine = Sherpa(model, libraries: libraries);
    } catch (error) {
      to.send('$error');
      return;
    }
    final asked = ReceivePort();
    asked.listen((message) {
      if (message case (final int id, final TransferableTypedData wav)) {
        try {
          final bytes = wav.materialize().asUint8List();
          to.send((id, engine.write(Int16List.sublistView(bytes, 44))));
        } catch (_) {
          to.send((id, null));
        }
      } else {
        engine.close();
        asked.close();
      }
    });
    to.send(asked.sendPort);
  }
}

/// The microphone of a computer with Windows or Linux.
class ComputerMicrophone implements Microphone {
  ComputerMicrophone([RecordPlatform? recorder]) : _given = recorder;

  final RecordPlatform? _given;
  RecordPlatform get _recorder => _given ?? RecordPlatform.instance;
  static const _id = 'flawlezz';
  bool _made = false;

  @override
  Future<OpenMicrophone> open(
    void Function(Int16List samples) hear, {
    required VoidCallback lost,
    required bool record,
  }) async {
    _ComputerSound? open;
    try {
      if (!_made) await _recorder.create(_id);
      _made = true;
      if (!await _recorder.hasPermission(_id)) throw MicrophoneFailure.denied;
      open = _ComputerSound(_recorder, _id, hear, lost, record: record);
      final sound = await _recorder.startStream(
        _id,
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: speechRate,
          numChannels: 1,
          // Otherwise it waits in silence for the microphone to return.
          audioRouteChange: AudioRouteChangeMode.stop,
        ),
      );
      return open..listen(sound);
    } on MicrophoneFailure {
      rethrow;
    } on PlatformException catch (error) {
      await open?.close();
      final said = error.message ?? '';
      throw said.contains('No input device')
          ? MicrophoneFailure.missing
          : said.contains('Cannot run parec')
          ? MicrophoneFailure.recorder
          : said.toLowerCase().contains('denied')
          ? MicrophoneFailure.denied
          : MicrophoneFailure.silent;
    } on Exception {
      await open?.close();
      throw MicrophoneFailure.silent;
    }
  }
}

class _ComputerSound implements OpenMicrophone {
  _ComputerSound(
    this._recorder,
    this._id,
    this._hear,
    this._lost, {
    required bool record,
  }) : _kept = record ? [] : null {
    // The sound itself does not end when the program behind it does.
    _stopped = _recorder.onStopped(_id).listen((_) => _ended());
  }

  final RecordPlatform _recorder;
  final String _id;
  final void Function(Int16List samples) _hear;
  final VoidCallback _lost;
  final List<Int16List>? _kept;
  late final StreamSubscription<RecordStop> _stopped;
  StreamSubscription<Uint8List>? _sound;
  int? _half;
  bool _closed = false, _gone = false;

  void listen(Stream<Uint8List> sound) =>
      _sound = sound.listen(_take, onDone: _ended, onError: (_) => _ended());

  void _ended() {
    if (_closed || _gone) return;
    _gone = true;
    _lost();
  }

  /// A piece can end halfway a sample.
  void _take(Uint8List piece) {
    final bytes = BytesBuilder(copy: true);
    if (_half case final half?) bytes.addByte(half);
    bytes.add(piece);
    final whole = bytes.takeBytes();
    _half = whole.length.isOdd ? whole.last : null;
    final samples = Int16List.sublistView(whole, 0, whole.length ~/ 2 * 2);
    _kept?.add(samples);
    _hear(samples);
  }

  @override
  Future<VoiceSound?> close() async {
    if (_closed) return null;
    _closed = true;
    try {
      await _recorder.stop(_id);
    } on Exception {
      // It was gone already.
    }
    await _sound?.cancel();
    await _stopped.cancel();
    return spokenWav(_kept ?? const []);
  }
}

/// Reads aloud with a program of the system.
abstract class _ProgramVoice implements ReadingVoice {
  Process? _reading;
  int _turn = 0;

  Future<Process> start(String text, String? language);

  @override
  Future<void> speak(String text, VoidCallback done) async {
    stop();
    final turn = _turn;
    final Process process;
    try {
      process = await start(text, languageOf(text));
    } on ProcessException {
      throw PlatformException(code: 'voice', message: missing);
    }
    unawaited(process.stdout.drain<void>());
    unawaited(process.stderr.drain<void>());
    if (turn != _turn) {
      process.kill();
      return;
    }
    _reading = process;
    unawaited(
      process.exitCode.then((_) {
        if (turn != _turn) return;
        _reading = null;
        done();
      }),
    );
  }

  /// Why there is no voice.
  String get missing;

  @override
  void stop() {
    _turn++;
    _reading?.kill();
    _reading = null;
  }
}

class _LinuxVoice extends _ProgramVoice {
  @override
  String get missing =>
      'No reading voice is installed. Install Speech Dispatcher and a voice to '
      'hear text read aloud.';

  @override
  Future<Process> start(String text, String? language) =>
      Process.start('spd-say', [
        '--wait',
        if (language != null) ...['--language', language],
        '--',
        text,
      ]);

  @override
  void stop() {
    final reading = _reading != null;
    super.stop();
    // Ending the program that asked does not end the voice.
    if (reading) {
      unawaited(
        Process.run('spd-say', ['--cancel']).then((_) {}, onError: (_) {}),
      );
    }
  }
}

class _WindowsVoice extends _ProgramVoice {
  @override
  String get missing => 'Speech is unavailable right now. You can keep typing.';

  /// The text goes along as data, never as part of the script.
  static const _script = r'''
$text = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String([Console]::In.ReadToEnd()))
Add-Type -AssemblyName System.Speech
$voice = New-Object System.Speech.Synthesis.SpeechSynthesizer
$known = $voice.GetInstalledVoices() | Where-Object { $_.Enabled -and $_.VoiceInfo.Culture.TwoLetterISOLanguageName -eq $env:FLAWLEZZ_LANGUAGE } | Select-Object -First 1
if ($known) { $voice.SelectVoice($known.VoiceInfo.Name) }
$voice.Speak($text)
''';

  @override
  Future<Process> start(String text, String? language) async {
    final process = await Process.start(
      'powershell.exe',
      [
        '-NoProfile',
        '-NonInteractive',
        '-EncodedCommand',
        base64Encode(
          Uint8List.sublistView(Uint16List.fromList(_script.codeUnits)),
        ),
      ],
      environment: {'FLAWLEZZ_LANGUAGE': language ?? ''},
    );
    process.stdin.write(base64Encode(utf8.encode(text)));
    await process.stdin.close();
    return process;
  }
}
