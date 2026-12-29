import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:learner_ui/voice.dart';

/// 16 kHz mono, the speech every recognizer takes.
const speechRate = 16000;

enum MicrophoneFailure implements Exception {
  blocked(
    'Allow microphone access for this site in your browser, then try again.',
  ),
  missing('No microphone found. Connect a microphone and try again.'),
  unsupported('This browser can’t record sound. Try a newer browser.'),
  denied(
    'Windows is blocking microphone access. In Settings > Privacy & security > '
    'Microphone, turn on “Let desktop apps access your microphone” and try '
    'again.',
  ),
  recorder(
    'Flawlezz needs parecord to record your voice. Install pulseaudio-utils '
    'and try again.',
  ),
  silent('The microphone couldn’t start. Try again or type your answer.');

  const MicrophoneFailure(this.message);
  final String message;
}

/// A microphone that is on.
abstract interface class OpenMicrophone {
  /// Turns it off and returns the recording, when there is one.
  Future<VoiceSound?> close();
}

/// The microphone of this device.
abstract interface class Microphone {
  /// Turns it on. [hear] gets the sound as it comes in at [speechRate], and
  /// [lost] tells that it stopped by itself. With [record] the sound is also
  /// kept in a small format until it closes. Throws a [MicrophoneFailure].
  Future<OpenMicrophone> open(
    void Function(Int16List samples) hear, {
    required VoidCallback lost,
    required bool record,
  });
}

abstract interface class ReadingVoice {
  /// Starts reading [text] and calls [done] at its end. Throws a
  /// [PlatformException] when it cannot start.
  FutureOr<void> speak(String text, VoidCallback done);
  void stop();
}

typedef WriteDown = Future<String> Function(Uint8List wav, String payer);

/// Speech where the system itself offers none to the app: a microphone, a
/// reading voice, and [write] turning sound into words, [online] or on this
/// device.
class AppSpeech implements VoiceHost {
  AppSpeech({
    required this.microphone,
    required this.voice,
    required this.write,
    this.online = true,
    this.prepare,
    this.giveUp,
    this.size,
    this.pace = LiveWords.usualPace,
  });

  @override
  final bool online;

  /// Gets ready to write speech down and reports which part is here, from 0 to
  /// 1. Throws a [PlatformException] when it cannot.
  final Future<void> Function(void Function(double part) progress)? prepare;

  /// Stops what [prepare] is fetching, which is [size] bytes in all.
  final VoidCallback? giveUp;
  final int? size;
  final Duration pace;
  final Microphone microphone;
  final ReadingVoice voice;
  final WriteDown write;

  void Function(MethodCall)? _receive;
  _Turn? _turn;
  int? _reading;

  /// The microphone turning on or off. There is one, so the next change waits.
  Future<void>? _switching;

  Future<T> _switch<T>(Future<T> Function() act) async {
    while (_switching != null) {
      await _switching;
    }
    final done = Completer<void>();
    _switching = done.future;
    try {
      return await act();
    } finally {
      _switching = null;
      done.complete();
    }
  }

  /// People press the button on their last syllable.
  static const _lastSyllable = Duration(milliseconds: 250);

  @override
  void listen(void Function(MethodCall event) receive) => _receive = receive;

  void _send(String method, int id, [Map<String, Object> data = const {}]) =>
      _receive?.call(MethodCall(method, {'id': id, ...data}));

  @override
  Future<void> call(String method, Map<Object?, Object?> arguments) async {
    switch (method) {
      case 'prepare':
        await prepare?.call(
          (part) => _receive?.call(
            MethodCall('progress', {'fraction': part, 'size': ?size}),
          ),
        );
      case 'start':
        await _start(
          arguments['id']! as int,
          arguments['payer']! as String,
          record: arguments['record'] == true,
        );
      case 'stop':
        await _turn?.finish(after: _lastSyllable);
      case 'speak':
        await _speak(arguments['id']! as int, arguments['text']! as String);
      case 'cancel':
        // Not when only a reading ends: the download may go on behind it.
        if (arguments['preparation'] == true) giveUp?.call();
        await _cancel();
      default:
        break;
    }
  }

  Future<void> _start(int id, String payer, {required bool record}) async {
    await _cancel();
    final turn = _turn = _Turn(
      this,
      id,
      LiveWords(
        (wav) => write(wav, payer),
        (text) => _send('transcript', id, {'text': text}),
        pace: pace,
      ),
    );
    try {
      await _switch(() async {
        if (_turn != turn) return;
        final open = await microphone.open(
          turn.hear,
          lost: turn.lost,
          record: record,
        );
        // The learner may have given up while permission was asked.
        _turn == turn ? turn.microphone = open : await open.close();
      });
    } on MicrophoneFailure catch (failure) {
      if (_turn == turn) _turn = null;
      turn.words.cancel();
      throw PlatformException(code: 'voice', message: failure.message);
    }
  }

  Future<void> _cancel() async {
    if (_reading != null) {
      _reading = null;
      voice.stop();
    }
    final turn = _turn;
    _turn = null;
    if (turn == null) return;
    turn.words.cancel();
    if (turn.microphone case final open?) await _switch(open.close);
  }

  Future<void> _speak(int id, String text) async {
    _reading = id;
    try {
      await voice.speak(text, () {
        if (_reading != id) return;
        _reading = null;
        _send('ended', id);
      });
    } on PlatformException {
      if (_reading == id) _reading = null;
      rethrow;
    }
  }
}

class _Turn {
  _Turn(this.host, this.id, this.words) {
    words.failed = () => finish(
      reason: host.online
          ? 'Listening stopped. We couldn’t reach the speech service. Your '
                'words so far are in the draft. Nothing was sent to the tutor.'
          : 'Speech recognition stopped. Your words are still in the answer '
                'field. Nothing was sent to your tutor.',
    );
  }

  final AppSpeech host;
  final int id;
  final LiveWords words;
  OpenMicrophone? microphone;
  bool _closing = false, _off = false;
  String? _trouble;

  void hear(Int16List samples) => words.add(samples);

  void lost() {
    if (_off) return;
    finish(
      reason:
          'Microphone disconnected. Your words are still in the answer field. '
          'Nothing was sent.',
    );
  }

  /// Turns the microphone off, and ends once the last words are written down.
  /// With a [reason] nobody asked for the end, so nothing may be sent.
  Future<void> finish({Duration after = Duration.zero, String? reason}) async {
    // Also when it goes wrong while the last words are coming in.
    _trouble ??= reason;
    if (_closing) return;
    _closing = true;
    await Future<void>.delayed(after);
    if (host._turn != this) return;
    _off = true;
    final open = microphone;
    final sound = open == null ? null : await host._switch(open.close);
    final all = await words.finish();
    if (host._turn != this) return;
    host._turn = null;
    final trouble =
        _trouble ??
        (all
            ? null
            : 'We couldn’t capture your last words. Check the end of your '
                  'draft. Nothing was sent to the tutor.');
    if (trouble != null) {
      return host._send('error', id, {'message': trouble});
    }
    if (sound != null) {
      host._send('recording', id, {'bytes': sound.bytes, 'type': sound.type});
    }
    host._send('ended', id);
  }
}

/// Turns sound into words while it comes in.
///
/// The unfinished part of a turn is written down again and again, so earlier
/// words can still change. At a pause a part becomes final, which keeps each
/// piece short however long someone talks.
class LiveWords {
  LiveWords(this._write, this._report, {this.pace = usualPace});

  final Future<String> Function(Uint8List wav) _write;
  final void Function(String text) _report;

  /// The service cannot be reached.
  void Function()? failed;

  /// The least time between two requests.
  final Duration pace;
  static const usualPace = Duration(milliseconds: 700);

  static const _frame = speechRate ~/ 20;

  /// Below this nobody is talking close to the microphone.
  static const _quiet = 0.004;

  /// From this length a part ends at its longest pause.
  static const _long = 10 * speechRate;
  static const _least = speechRate ~/ 2;
  static const _tries = 4;

  // What was said since the last final part.
  final _pieces = <Int16List>[];
  int _length = 0;

  /// How much of it the last request held.
  int _written = 0;
  String _final = '';
  int _misses = 0;
  bool _over = false, _cancelled = false;
  Future<void>? _running;

  /// The request under way holds words that become final, so what follows has
  /// to wait for it.
  bool _closing = false;

  void add(Int16List samples) {
    if (_over || samples.isEmpty) return;
    _pieces.add(samples);
    _length += samples.length;
    if (_running == null && _length - _written >= _least) {
      _running = _follow().whenComplete(() => _running = null);
    }
  }

  void cancel() {
    _over = _cancelled = true;
    _pieces.clear();
  }

  /// Writes down what is left. False when that did not work.
  Future<bool> finish() async {
    _over = true;
    if (_closing) await _running;
    if (_length == _written || _pieces.isEmpty) return true;
    final part = _part();
    if (_silent(part)) return true;
    for (var tries = 0; tries < 2 && !_cancelled; tries++) {
      try {
        final text = await _write(speechWav(_padded(part)));
        if (!_cancelled) _tell(text);
        return true;
      } on Exception {
        // Once more. The learner is waiting, so not for long.
      }
    }
    return false;
  }

  Future<void> _follow() async {
    while (!_over && _length - _written >= _least) {
      final started = Stopwatch()..start();
      final part = _part();
      if (_silent(part)) {
        // Keeps the start of a word that is only just beginning.
        _drop(math.max(0, part.length - _frame * 4));
        _written = _length;
        return;
      }
      if (part.length < _long && _silent(part, _written)) {
        // A pause to think changes no words.
        _written = part.length;
        return;
      }
      final end = part.length >= _long ? _pause(part) : part.length;
      final closing = _closing = end < part.length;
      try {
        // What follows a final part is written down along with it. Otherwise
        // those words would leave the screen until the next request.
        final rest = Int16List.sublistView(part, end);
        final [text, ahead] = await Future.wait([
          _write(speechWav(Int16List.sublistView(part, 0, end))),
          if (_silent(rest))
            Future.value('')
          else
            _write(speechWav(_padded(rest))),
        ]);
        if (_cancelled) return;
        _misses = 0;
        if (_over && !closing) {
          // The last words follow with this part in them.
          return;
        }
        if (closing) {
          _final = _joined(text);
          _tell(ahead);
          _drop(end);
          _written = rest.length;
        } else {
          _written = part.length;
          _tell(text);
        }
      } on Exception {
        // The last words then hold this part too.
        if (_over) return;
        if (++_misses >= _tries) {
          // Whoever hears this waits for this request to end.
          scheduleMicrotask(() => failed?.call());
          return;
        }
      }
      final rest =
          (_misses == 0 ? pace : pace * (2 << _misses)) - started.elapsed;
      if (!_over && rest > Duration.zero) await Future<void>.delayed(rest);
    }
  }

  void _tell(String text) => _report(_joined(text));

  String _joined(String text) =>
      [_final, text.trim()].where((part) => part.isNotEmpty).join(' ');

  Int16List _part() {
    if (_pieces.length > 1) {
      final whole = Int16List(_length);
      var at = 0;
      for (final piece in _pieces) {
        whole.setAll(at, piece);
        at += piece.length;
      }
      _pieces
        ..clear()
        ..add(whole);
    }
    return _pieces.firstOrNull ?? Int16List(0);
  }

  void _drop(int samples) {
    final part = _part();
    _pieces
      ..clear()
      ..add(Int16List.sublistView(part, samples));
    _length = part.length - samples;
  }

  static bool _silent(Int16List part, [int from = 0]) {
    for (var at = from; at < part.length; at += _frame) {
      if (_loudness(part, at, at + _frame) >= _quiet) return false;
    }
    return true;
  }

  static double _loudness(Int16List part, int from, int to) {
    final end = math.min(to, part.length);
    var sum = 0.0;
    for (var i = from; i < end; i++) {
      final sample = part[i] / 32768;
      sum += sample * sample;
    }
    return math.sqrt(sum / math.max(1, end - from));
  }

  /// The middle of the quietest moment, away from both ends.
  static int _pause(Int16List part) {
    const span = _frame * 6;
    var best = double.infinity;
    var at = part.length;
    for (
      var from = 3 * speechRate;
      from + span <= part.length - speechRate;
      from += _frame
    ) {
      final loudness = _loudness(part, from, from + span);
      if (loudness < best) {
        best = loudness;
        at = from + span ~/ 2;
      }
    }
    return at;
  }

  /// Recognizers refuse less than about a second. A short "yes" still counts.
  static Int16List _padded(Int16List part) => part.length >= speechRate
      ? part
      : (Int16List(speechRate)..setAll(0, part));
}

/// What the server takes in one recording (backend/convex/recordings.ts).
const _mostBytes = 5 << 20;

/// The recording of [pieces] for the tutor, for a device that cannot make it
/// smaller. A long one keeps every second sample, still clear enough for
/// speech. Null when it is too long even so; the words then go alone.
VoiceSound? spokenWav(List<Int16List> pieces) {
  final length = pieces.fold(0, (sum, piece) => sum + piece.length);
  final step = length * 2 > _mostBytes - 44 ? 2 : 1;
  if (length == 0 || length * 2 ~/ step > _mostBytes - 44) return null;
  final kept = Int16List(length ~/ step);
  var at = 0, held = 0, count = 0;
  for (final piece in pieces) {
    for (final sample in piece) {
      held += sample;
      if (++count < step) continue;
      if (at < kept.length) kept[at++] = held ~/ step;
      held = count = 0;
    }
  }
  return (bytes: speechWav(kept, rate: speechRate ~/ step), type: 'audio/wav');
}

/// [samples] as a WAV file.
Uint8List speechWav(Int16List samples, {int rate = speechRate}) {
  final file = Uint8List(44 + samples.length * 2);
  final head = ByteData.sublistView(file);
  void word(int at, String text) => file.setAll(at, text.codeUnits);
  word(0, 'RIFF');
  head.setUint32(4, file.length - 8, Endian.little);
  word(8, 'WAVEfmt ');
  head
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, 1, Endian.little)
    ..setUint32(24, rate, Endian.little)
    ..setUint32(28, rate * 2, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little);
  word(36, 'data');
  head.setUint32(40, samples.length * 2, Endian.little);
  file.setAll(44, Uint8List.sublistView(samples));
  return file;
}

const _common = {
  'en': 'the and is of to that you what it with are this how',
  'nl': 'de het een en van dat je niet wat is met zijn hoe',
  'de': 'der die das und ist nicht ein du was mit wie sie zu',
  'fr': 'le la les et est une des que vous dans pas pour qui',
  'es': 'el los las y es una que de con por como no para',
  'it': 'il lo gli e che una di non per con come sono della',
  'pt': 'o os as e que uma de não para com como do da',
  'pl': 'i w nie na to jest się co z że jak do są',
};

/// The language [text] is most likely in, so it is read by a voice that speaks
/// it. Null when too little of it tells.
String? languageOf(String text) {
  final words = text.toLowerCase().split(RegExp(r'[^\p{L}]+', unicode: true));
  String? best;
  var most = 1, second = 0;
  for (final MapEntry(key: language, value: common) in _common.entries) {
    final known = common.split(' ').toSet();
    final count = words.where(known.contains).length;
    if (count > most) {
      second = best == null ? 0 : most;
      most = count;
      best = language;
    } else if (count > second) {
      second = count;
    }
  }
  return most == second ? null : best;
}

/// [text] in pieces a reading voice takes: browsers stop halfway a long one.
List<String> sentences(String text) => [
  for (final match in RegExp(
    r'(?:[^.!?…\n]|[.!?…](?!\s|$)){1,180}(?:[.!?…]+(?=\s|$)|\n|(?=\s)|$)|\S+',
  ).allMatches(text))
    if (match[0]!.trim() case final piece when piece.isNotEmpty) piece,
];
