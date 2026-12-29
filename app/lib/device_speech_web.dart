import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:learner_ui/voice.dart';
import 'package:web/web.dart' as web;

import 'online_speech.dart';

VoiceHost? deviceSpeech(WriteDown write) => OnlineSpeech(
  microphone: _BrowserMicrophone(),
  voice: _BrowserVoice(),
  write: write,
);

/// Hands over the sound in tenths of a second, away from the drawing of the page.
const _worklet = '''
registerProcessor('flawlezz-speech', class extends AudioWorkletProcessor {
  constructor() {
    super();
    this.held = new Float32Array(Math.ceil(sampleRate / 10));
    this.at = 0;
  }
  process([input]) {
    const sound = input[0];
    if (sound) for (const sample of sound) {
      this.held[this.at++] = sample;
      if (this.at === this.held.length) {
        this.port.postMessage(this.held.slice());
        this.at = 0;
      }
    }
    return true;
  }
});
''';

class _Open implements OpenMicrophone {
  _Open(this.stream, this.context);
  final web.MediaStream stream;
  final web.AudioContext context;
  web.MediaRecorder? recorder;
  final chunks = <web.Blob>[];

  @override
  Future<VoiceSound?> close() async {
    final recorder = this.recorder;
    if (recorder == null || recorder.state == 'inactive') {
      release();
      return null;
    }
    final stopped = Completer<void>();
    recorder.onstop = ((web.Event _) => stopped.complete()).toJS;
    recorder.stop();
    try {
      await stopped.future.timeout(const Duration(seconds: 3));
    } on TimeoutException {
      return null;
    } finally {
      release();
    }
    final sound = web.Blob(chunks.toJS);
    final bytes = (await sound.arrayBuffer().toDart).toDart.asUint8List();
    if (bytes.isEmpty) return null;
    return (bytes: bytes, type: recorder.mimeType.split(';').first);
  }

  void release() {
    for (final track in stream.getTracks().toDart) {
      track.onended = null;
      track.stop();
    }
    if (context.state != 'closed') context.close();
  }
}

class _BrowserMicrophone implements Microphone {
  /// Every kind here is one the tutor can hear. A browser without any of them
  /// sends the words alone.
  static const _types = [
    'audio/mp4;codecs=mp4a.40.2',
    'audio/mp4;codecs=opus',
    'audio/mp4',
    'audio/ogg;codecs=opus',
  ];

  @override
  Future<OpenMicrophone> open(
    void Function(Int16List samples) hear, {
    required VoidCallback lost,
    required bool record,
  }) async {
    final navigator = web.window.navigator;
    if (!(navigator as JSObject).has('mediaDevices') ||
        !(web.window as JSObject).has('AudioWorkletNode')) {
      throw MicrophoneFailure.unsupported;
    }
    final web.MediaStream stream;
    try {
      stream = await navigator.mediaDevices
          .getUserMedia(
            web.MediaStreamConstraints(
              audio: web.MediaTrackConstraints(
                echoCancellation: true.toJS,
                noiseSuppression: true.toJS,
                autoGainControl: true.toJS,
              ),
            ),
          )
          .toDart;
    } on Object catch (error) {
      throw switch (error) {
        final JSObject refused
            when refused.getProperty<JSAny?>('name'.toJS).dartify() ==
                'NotAllowedError' =>
          MicrophoneFailure.blocked,
        _ => MicrophoneFailure.missing,
      };
    }
    final context = web.AudioContext();
    final open = _Open(stream, context);
    try {
      final code = web.URL.createObjectURL(
        web.Blob(
          [_worklet.toJS].toJS,
          web.BlobPropertyBag(type: 'text/javascript'),
        ),
      );
      try {
        await context.audioWorklet.addModule(code).toDart;
      } finally {
        web.URL.revokeObjectURL(code);
      }
      final source = context.createMediaStreamSource(stream);
      final node = web.AudioWorkletNode(context, 'flawlezz-speech');
      final rate = _Rate(context.sampleRate.toDouble());
      node.port.onmessage = ((web.MessageEvent event) {
        hear(rate.lower((event.data! as JSFloat32Array).toDart));
      }).toJS;
      source.connect(node);
      // It stays silent, but sound only runs towards the speakers.
      node.connect(context.destination);
      if (context.state == 'suspended') await context.resume().toDart;
      if (record) _record(open);
      for (final track in stream.getTracks().toDart) {
        track.onended = ((web.Event _) => lost()).toJS;
      }
      return open;
    } on Object {
      open.release();
      throw MicrophoneFailure.unsupported;
    }
  }

  void _record(_Open open) {
    final type = _types
        .where((type) => web.MediaRecorder.isTypeSupported(type))
        .firstOrNull;
    if (type == null) return;
    open.recorder =
        web.MediaRecorder(
            open.stream,
            web.MediaRecorderOptions(mimeType: type, audioBitsPerSecond: 32000),
          )
          ..ondataavailable = ((web.BlobEvent event) {
            if (event.data.size > 0) open.chunks.add(event.data);
          }).toJS
          ..start();
  }
}

/// Brings the sound of any microphone to [speechRate]. Averaging what falls
/// together keeps higher tones from turning into noise.
class _Rate {
  _Rate(double from) : _step = from / speechRate;
  final double _step;
  double _next = 0;
  int _at = 0;
  double _sum = 0;
  int _count = 0;

  Int16List lower(Float32List sound) {
    final out = Int16List((sound.length / _step).ceil() + 1);
    var length = 0;
    for (final sample in sound) {
      _sum += sample;
      _count++;
      if (++_at >= _next + _step) {
        _next += _step;
        out[length++] = (math.max(-1, math.min(1, _sum / _count)) * 32767)
            .round();
        _sum = 0;
        _count = 0;
      }
    }
    // The count starts over, so a long turn stays exact.
    _next -= _at;
    _at = 0;
    return Int16List.sublistView(out, 0, length);
  }
}

class _BrowserVoice implements ReadingVoice {
  int _reading = 0;

  @override
  void speak(String text, VoidCallback done) {
    stop();
    final mine = _reading;
    final pieces = sentences(text);
    final language = languageOf(text);
    void next(int index) {
      if (mine != _reading) return;
      if (index >= pieces.length) return done();
      final piece = web.SpeechSynthesisUtterance(pieces[index]);
      if (language != null) {
        piece.lang = language;
        final voice = web.window.speechSynthesis
            .getVoices()
            .toDart
            .where((voice) => voice.lang.toLowerCase().startsWith(language))
            .firstOrNull;
        if (voice != null) piece.voice = voice;
      }
      piece
        ..onend = ((web.Event _) => next(index + 1)).toJS
        ..onerror = ((web.Event _) {
          if (mine == _reading) done();
        }).toJS;
      web.window.speechSynthesis.speak(piece);
    }

    next(0);
  }

  @override
  void stop() {
    _reading++;
    web.window.speechSynthesis.cancel();
  }
}
