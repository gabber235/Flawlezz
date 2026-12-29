import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

sealed class VoiceEvent {
  const VoiceEvent();
}

/// Everything heard since this dictation started, replacing earlier versions.
class VoiceTranscript extends VoiceEvent {
  const VoiceTranscript(this.text);
  final String text;
}

class VoiceEnded extends VoiceEvent {
  const VoiceEnded({this.complete = true});

  /// Whether every word was recognized. Another session can end this one first.
  final bool complete;
}

/// The sound of what was said since this dictation started. It comes after the
/// last words, and only when [SpokenAnswer.hears] asked for it.
class VoiceRecorded extends VoiceEvent {
  const VoiceRecorded(this.sound);
  final VoiceSound sound;
}

typedef VoiceSound = ({Uint8List bytes, String type});

class VoiceFailed extends VoiceEvent {
  const VoiceFailed(this.message);
  final String message;
}

typedef VoiceListener = void Function(VoiceEvent event);

/// The microphone and reading voice of a device that has none built in to the
/// app. It keeps to what `VoiceChannel.swift` promises: the same methods, the
/// same events through [listen], and a [PlatformException] for a refusal.
abstract interface class VoiceHost {
  /// Whether speech goes to a service to be written down.
  bool get online;
  Future<void> call(String method, Map<Object?, Object?> arguments);
  void listen(void Function(MethodCall event) receive);
}

/// What one learner said aloud for the answer they are making, and what
/// happens to their voice with the model that answers them.
///
/// A recording goes along only while its words are still all in the answer.
/// Someone who takes words out does not want them heard either.
class SpokenAnswer extends ChangeNotifier {
  /// Who pays when speech is written down online. Empty until that is known.
  String get payer => _payer;
  String _payer = '';

  /// Whether the tutor hears a recording, next to reading the words.
  bool get hears => _hears;
  bool _hears = false;

  /// Whether speech can be written down online, for a device that cannot.
  bool get written => _written;
  bool _written = false;

  void plan({
    required String payer,
    required bool hears,
    required bool written,
  }) {
    if (_disposed) return;
    _payer = payer;
    _hears = hears;
    _written = written;
    notifyListeners();
  }

  /// How many recordings the server takes with one answer.
  static const most = 10;
  final _said = <({String words, VoiceSound sound, int times})>[];

  /// Keeps the [sound] of [words], which now stand in [draft].
  void keep(String words, VoiceSound sound, String draft) {
    if (words.isEmpty) return;
    _said.add((words: words, sound: sound, times: 0));
    if (_said.length > most) _said.removeAt(0);
    _count(draft);
  }

  /// Lets go of every recording whose words were taken out of [draft]. Words
  /// that stand there more than once say nothing about which of them were
  /// spoken, so losing any one of them counts.
  void follow(String draft) {
    _said.removeWhere((said) => !_holds(draft, said));
    _count(draft);
  }

  void _count(String draft) {
    for (final (at, said) in _said.indexed) {
      _said[at] = (
        words: said.words,
        sound: said.sound,
        times: said.words.allMatches(draft).length,
      );
    }
  }

  static bool _holds(
    String text,
    ({String words, VoiceSound sound, int times}) said,
  ) => said.words.allMatches(text).length >= math.max(1, said.times);

  void clear() => _said.clear();

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// The recordings that belong with the answer [text], oldest first.
  List<VoiceSound> of(String text) => [
    for (final said in _said)
      if (_holds(text, said)) said.sound,
  ];
}

/// The microphone and the reading voice of this computer.
///
/// There is one of each, so there is one session at a time. Opening another
/// ends the first, which also keeps the reading voice out of the microphone.
/// Events of a closed session never reach a listener.
class VoiceDevice {
  static final shared = VoiceDevice();
  static const _channel = MethodChannel('flawlezz/voice');

  /// Whether the learner is talking with the tutor, so that a lesson started
  /// from a spoken conversation opens with a spoken question.
  bool talking = false;

  int _last = 0;
  ({int id, VoiceListener listener})? _session;

  /// Whether this kind of computer has speech at all.
  static bool get supported =>
      _host != null ||
      (!kIsWeb && defaultTargetPlatform == TargetPlatform.macOS);

  /// Whether speech is written down by a service instead of on this device.
  static bool get online => _host?.online ?? false;
  static VoiceHost? _host;

  /// Gives this device a microphone and reading voice. Call it once, before the
  /// first screen.
  static void install(VoiceHost host) => _host = host;

  void _listen() => switch (_host) {
    final host? => host.listen(_receive),
    null => _channel.setMethodCallHandler(_receive),
  };

  /// Gets speech recognition ready, which can take a while the first time.
  /// It never opens the microphone or asks for permission. Completes with why
  /// it failed, or null once it is ready.
  Future<String?> prepare() {
    _listen();
    return _attempt('prepare').whenComplete(() => download.value = null);
  }

  /// Which part of speech recognition is on this computer, from 0 to 1, while
  /// [prepare] downloads it. Null when nothing is coming in.
  final download = ValueNotifier<double?>(null);

  /// How many bytes [download] is about in all, when that is known.
  int? downloadSize;

  /// Gives up on [prepare]. Nothing is listening yet, so nothing can go wrong
  /// that the learner should know about.
  void abandon() {
    if (_session == null) unawaited(_attempt('cancel', {'preparation': true}));
  }

  /// Completes with whether the microphone is on for this session.
  Future<bool> start(VoiceListener listener, SpokenAnswer answer) =>
      _open(listener, 'start', {'record': answer.hears, 'payer': answer.payer});

  Future<bool> speak(VoiceListener listener, String text) =>
      _open(listener, 'speak', {'text': text});

  Future<bool> _open(
    VoiceListener listener,
    String method, [
    Map<String, Object> arguments = const {},
  ]) async {
    _listen();
    final before = _session;
    final id = ++_last;
    _session = (id: id, listener: listener);
    if (before != null) {
      unawaited(_invoke('cancel', before));
      before.listener(const VoiceEnded(complete: false));
    }
    final failure = await _attempt(method, {...arguments, 'id': id});
    if (_session?.id != id) return false;
    if (failure != null) {
      _session = null;
      listener(VoiceFailed(failure));
    }
    return failure == null;
  }

  /// Ends dictation after its last words. [VoiceEnded] follows them.
  void stop(VoiceListener listener) {
    final session = _session;
    if (session?.listener == listener) unawaited(_invoke('stop', session!));
  }

  /// Ends the session of [listener] at once, without further events unless
  /// the computer reports that it could not.
  void cancel(VoiceListener listener) {
    final session = _session;
    if (session?.listener != listener) return;
    _session = null;
    unawaited(_invoke('cancel', session!));
  }

  /// Ends [session] when the computer refuses [method]. A newer session has
  /// replaced it on the computer too, so then the refusal no longer matters.
  Future<void> _invoke(
    String method,
    ({int id, VoiceListener listener}) session,
  ) async {
    final failure = await _attempt(method);
    if (failure == null || _last != session.id) return;
    _session = null;
    session.listener(VoiceFailed(failure));
  }

  Future<String?> _attempt(
    String method, [
    Map<String, Object> arguments = const {},
  ]) async {
    try {
      if (_host case final host?) {
        await host.call(method, arguments);
      } else {
        await _channel.invokeMethod<void>(
          method,
          arguments.isEmpty ? null : arguments,
        );
      }
      return null;
    } on PlatformException catch (error) {
      return error.message ?? _unavailable;
    } on MissingPluginException {
      return _unavailable;
    }
  }

  static const _unavailable =
      'Speech is unavailable right now. You can keep typing.';

  Future<void> _receive(MethodCall call) async {
    final session = _session;
    final data = call.arguments;
    if (call.method == 'progress' && data is Map) {
      if (data['fraction'] case final double part) {
        // All of it is here, and what follows is getting it ready.
        downloadSize = data['size'] as int?;
        download.value = part < 1 ? part : null;
      }
      return;
    }
    if (session == null || data is! Map || data['id'] != session.id) return;
    switch (call.method) {
      case 'transcript':
        if (data['text'] case final String text) {
          session.listener(VoiceTranscript(text));
        }
      case 'recording':
        if (data case {
          'bytes': final Uint8List bytes,
          'type': final String type,
        }) {
          session.listener(VoiceRecorded((bytes: bytes, type: type)));
        }
      case 'ended':
        _session = null;
        session.listener(const VoiceEnded());
      case 'error':
        _session = null;
        final message = data['message'];
        session.listener(
          VoiceFailed(message is String ? message : _unavailable),
        );
    }
  }
}

enum VoicePhase { idle, preparing, starting, listening, finishing, reading }

/// Speech for one screen: dictation into its draft and reading aloud.
///
/// Dictation only ever writes to the draft. Only [handOver] sends it, once the
/// last words are in. Silence never does. Words that were already typed stay around the dictated ones, and any other change to
/// the draft ends dictation, so a late transcript cannot undo an edit.
/// Listeners hear about [phase] and [message], not about each word.
class VoiceController extends ChangeNotifier {
  VoiceController([VoiceDevice? device, SpokenAnswer? answer])
    : _device = device ?? VoiceDevice.shared,
      answer = answer ?? SpokenAnswer() {
    _device.download.addListener(_downloaded);
    this.answer.addListener(notifyListeners);
  }

  /// What was said for the draft, for the tutor to hear.
  final SpokenAnswer answer;

  /// How much of speech recognition has arrived, such as "12% of 2.7 GB",
  /// while this waits for it.
  String? get downloaded => switch (_device.download.value) {
    final part? when _phase == VoicePhase.preparing =>
      '${(part * 100).floor()}%'
          '${switch (_device.downloadSize) {
            final size? => ' of ${(size / 1e9).toStringAsFixed(1)} GB',
            null => '',
          }}',
    _ => null,
  };

  void _downloaded() {
    if (_phase == VoicePhase.preparing) notifyListeners();
  }

  /// How long after a tap the microphone may still turn on by itself. Beyond
  /// it the learner has moved on, and is asked to tap again.
  static const patience = Duration(milliseconds: 1500);

  final VoiceDevice _device;
  late final VoiceListener _listener = _receive;
  bool _disposed = false;

  VoicePhase get phase => _phase;
  VoicePhase _phase = VoicePhase.idle;

  /// Why speech ended, when the learner did not end it.
  String? get message => _message;
  String? _message;

  bool get available =>
      VoiceDevice.supported && (!VoiceDevice.online || answer.written);

  /// Whether getting ready takes so long that it will not lead to listening
  /// without another tap.
  bool get warming => _phase == VoicePhase.preparing && _patience == null;
  Timer? _patience;

  /// What to say once the last words are in, when leaving ended dictation.
  String? _farewell;

  /// What sends the draft once the last words are in.
  VoidCallback? _handOver;

  /// Whether the draft holds words that were spoken. It does until it is
  /// emptied, so an answer that was refused is still a spoken one.
  bool get spoken => _spoken;
  bool _spoken = false;

  /// Whether replies to spoken answers are read aloud by themselves.
  bool get repliesAloud => _repliesAloud;
  bool _repliesAloud = true;

  /// Whether the last answer was spoken.
  bool _conversing = false;

  /// The learner spoke last, so the reply after the turn [after] is spoken too.
  ({Object? after})? _awaited;

  /// Marks the latest [dictate], so that an abandoned one cannot continue.
  int _attempt = 0;

  bool get hasStatus => _phase != VoicePhase.idle || _message != null;
  bool get reading => _phase == VoicePhase.reading;

  /// Whether the microphone is on, turning on, or its words still arriving.
  /// Getting ready is none of these: typing and sending go on as usual.
  bool get dictating => switch (_phase) {
    VoicePhase.starting || VoicePhase.listening || VoicePhase.finishing => true,
    VoicePhase.idle || VoicePhase.preparing || VoicePhase.reading => false,
  };

  // The draft that dictation writes to, and what surrounds the new words.
  TextEditingController? _draft;
  late TextEditingValue _original;
  late String _head, _tail, _written, _words;
  late bool _spokenBefore;

  // The draft that was last spoken in, also after dictation has ended.
  TextEditingController? _source;

  /// Listens at the caret of [draft], or at its end without one.
  ///
  /// Recognition gets ready first. When that takes longer than [patience], or
  /// the learner turns to something else, the microphone stays off and
  /// [message] says that it is ready.
  Future<void> dictate(TextEditingController draft) async {
    if (dictating || _phase == VoicePhase.preparing || !available) return;
    silence();
    final attempt = ++_attempt;
    final text = draft.text;
    _patience = Timer(patience, _loseInterest);
    _become(VoicePhase.preparing);
    final failure = await _device.prepare();
    if (_disposed || attempt != _attempt) return;
    final wanted = !warming && draft.text == text;
    _endPatience();
    if (failure != null) return _become(VoicePhase.idle, failure);
    if (!wanted) {
      return _become(VoicePhase.idle, 'Microphone ready. Tap to speak.');
    }
    await _listen(draft);
  }

  void _endPatience() {
    _patience?.cancel();
    _patience = null;
  }

  void _changed() {
    if (!_spoken || dictating) return;
    answer.follow(_source!.text);
    if (_source!.text.trim().isNotEmpty) return;
    _spoken = false;
    answer.clear();
    notifyListeners();
  }

  /// Another draft takes the place of the one that was spoken in.
  void changeDraft() {
    _source?.removeListener(_changed);
    _source = null;
    _spoken = false;
    answer.clear();
    silence();
  }

  void _loseInterest() {
    _endPatience();
    notifyListeners();
  }

  Future<void> _listen(TextEditingController draft) async {
    final text = draft.text;
    final at = draft.selection.isValid ? draft.selection.end : text.length;
    _original = draft.value.copyWith(composing: TextRange.empty);
    _head = text.substring(0, at);
    _tail = text.substring(at);
    _written = text;
    _words = '';
    if (text.trim().isEmpty) answer.clear();
    _spoken = _spokenBefore = _spoken && text.trim().isNotEmpty;
    _source?.removeListener(_changed);
    _source = draft..addListener(_changed);
    _draft = draft..addListener(_edited);
    _become(VoicePhase.starting);
    final on = await _device.start(_listener, answer);
    if (on && _phase == VoicePhase.starting) _become(VoicePhase.listening);
  }

  /// Ends dictation and keeps its words, including the last ones spoken.
  void stop() {
    switch (_phase) {
      case VoicePhase.preparing || VoicePhase.starting || VoicePhase.reading:
        silence();
      case VoicePhase.listening:
        _become(VoicePhase.finishing);
        _device.stop(_listener);
      case VoicePhase.idle || VoicePhase.finishing:
        break;
    }
  }

  /// Ends dictation and calls [send] once its last words are in the draft.
  /// Nothing is sent when no words were heard, when recognition fails or when
  /// the learner changes or discards the draft in the meantime.
  void handOver(VoidCallback send) {
    if (_phase != VoicePhase.listening) return;
    _become(VoicePhase.finishing, null, send);
    _device.stop(_listener);
  }

  /// Whether the answer is about to be sent, so what goes along must not
  /// change any more.
  bool get handingOver => _handOver != null;

  /// The draft was sent while [turn] was the latest one.
  void sent(Object? turn) {
    _conversing = _spoken;
    _device.talking = _spoken && _repliesAloud;
    _awaited = _spoken ? (after: turn) : null;
  }

  /// The tutor finished [turn]. A spoken answer gets a spoken reply, unless the
  /// learner turned that off, has the floor again or is not [here] to listen.
  void replied(Object? turn, String text, {required bool here}) {
    final awaited = _awaited;
    if (awaited == null || awaited.after == turn) return;
    _awaited = null;
    if (_repliesAloud && here) unawaited(read(text));
  }

  /// The tutor speaks first here. It does so aloud when the learner was
  /// talking on the screen before.
  void opening() {
    if (!available || !_device.talking) return;
    _conversing = true;
    _awaited = (after: null);
  }

  /// The learner stopped the reply, so it is not read either.
  void waive() => _awaited = null;

  /// Reads [text] because the learner asked, and later replies again too.
  void readAloud(String text) {
    _repliesAloud = true;
    unawaited(read(text));
  }

  /// Ends reading. In a spoken conversation later replies stay silent too.
  void stopReading() {
    if (_conversing) _repliesAloud = _device.talking = false;
    silence();
  }

  /// Ends dictation and puts the draft back as it was before. While speech
  /// is only getting ready this gives up on that instead.
  void discard() {
    if (_phase == VoicePhase.preparing) {
      silence();
      _device.abandon();
      return;
    }
    if (!dictating) return;
    final draft = _draft!;
    final original = _original;
    _spoken = _spokenBefore;
    silence();
    draft.value = original;
  }

  Future<void> read(String text) async {
    if (dictating || !available || text.trim().isEmpty) return;
    silence();
    _become(VoicePhase.reading);
    await _device.speak(_listener, text);
  }

  /// Ends listening and reading at once. Words already shown stay. Speech
  /// that is getting ready may finish that, but will not listen.
  void silence() {
    if (_phase == VoicePhase.idle) return;
    _attempt++;
    _endPatience();
    _device.cancel(_listener);
    _become(VoicePhase.idle);
  }

  /// Ends speech when another page covers this one. The microphone goes off at
  /// once, and the last words spoken still arrive in the draft.
  void settle() => switch (_phase) {
    VoicePhase.listening => stop(),
    VoicePhase.finishing => null,
    _ => silence(),
  };

  /// How long someone who goes away waits for their last words.
  static const parting = Duration(seconds: 4);

  /// Ends speech like [settle], and completes once the last words are in the
  /// draft or after [parting].
  Future<void> partWith() async {
    settle();
    if (_phase != VoicePhase.finishing) return;
    _partingEnds ??= Timer(parting, silence);
    await (_parted ??= Completer()).future;
  }

  Timer? _partingEnds;
  Completer<void>? _parted;

  void _part() {
    _partingEnds?.cancel();
    _partingEnds = null;
    _parted?.complete();
    _parted = null;
  }

  /// Ends listening when the learner turns to another app.
  ///
  /// The permission question also takes the focus, so a microphone that is
  /// still turning on is left alone. The microphone goes off at once, and the
  /// last words spoken still arrive.
  void loseFocus() {
    if (_phase == VoicePhase.preparing) return _loseInterest();
    if (_phase != VoicePhase.listening) return;
    stop();
    _farewell = 'Listening stopped when you left Flawlezz.';
  }

  /// Ends speech when the app is out of sight. Getting ready goes on, so that
  /// the learner can return to a microphone that works, and so do the last
  /// words, because their microphone is already off.
  void hide() => switch (_phase) {
    VoicePhase.preparing => _loseInterest(),
    VoicePhase.finishing => null,
    _ => silence(),
  };

  void dismiss() {
    if (_message != null) _become(_phase);
  }

  void _become(VoicePhase next, [String? message, VoidCallback? handOver]) {
    if (next == VoicePhase.idle || next == VoicePhase.reading) _release();
    _farewell = null;
    _handOver = handOver;
    _phase = next;
    _message = message;
    if (next != VoicePhase.finishing) _part();
    notifyListeners();
  }

  void _release() {
    _draft?.removeListener(_edited);
    _draft = null;
  }

  void _receive(VoiceEvent event) {
    if (_disposed) return;
    switch (event) {
      case VoiceTranscript(:final text):
        if (!dictating) return;
        _write(text.trim());
        if (_phase == VoicePhase.starting) _become(VoicePhase.listening);
      case VoiceRecorded(:final sound):
        if (dictating) answer.keep(_words, sound, _source!.text);
      case VoiceEnded(:final complete):
        final heard = dictating && _written != _original.text;
        final send = heard && complete ? _handOver : null;
        _become(VoicePhase.idle, switch (_phase) {
          VoicePhase.idle || VoicePhase.preparing || VoicePhase.reading => null,
          _ when _farewell != null => _farewell,
          _ when !heard => 'I didn’t hear anything. Nothing was sent.',
          VoicePhase.finishing => null,
          _ => 'Listening stopped. Your words are in the draft.',
        });
        send?.call();
      case VoiceFailed(:final message):
        _become(VoicePhase.idle, message);
    }
  }

  void _write(String words) {
    final before = _head.isEmpty || _head.trimRight() != _head ? '' : ' ';
    final after = _tail.isEmpty || RegExp(r'^[\s.,;:!?)]').hasMatch(_tail)
        ? ''
        : ' ';
    final value = words.isEmpty
        ? _original
        : TextEditingValue(
            text: '$_head$before$words$after$_tail',
            selection: TextSelection.collapsed(
              offset: _head.length + before.length + words.length,
            ),
          );
    _written = value.text;
    _words = words;
    _spoken = _spokenBefore || words.isNotEmpty;
    _draft!.value = value;
  }

  void _edited() {
    if (_draft!.text == _written) return;
    _device.cancel(_listener);
    _become(VoicePhase.idle, 'You started typing, so dictation stopped.');
  }

  @override
  void dispose() {
    _disposed = true;
    _part();
    _device.download.removeListener(_downloaded);
    answer.removeListener(notifyListeners);
    _endPatience();
    _release();
    _source?.removeListener(_changed);
    _device.cancel(_listener);
    super.dispose();
  }
}
