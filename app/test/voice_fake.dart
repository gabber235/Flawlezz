import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learner/lessons.dart';
import 'package:learner_ui/voice.dart';

/// A server that never heard of voices, for tests about something else.
mixin SilentLessons implements Lessons {
  @override
  Future<void> planVoice(SpokenAnswer answer, String payer) async {}

  @override
  Future<List<String>> record(SpokenAnswer answer, String text) async =>
      const [];
}

/// The native side of speech: records calls and sends events on request.
class FakeSpeech {
  FakeSpeech() {
    _messenger.setMockMethodCallHandler(_channel, (call) async {
      calls.add(call);
      await hold[call.method]?.future;
      if (refuse[call.method] case final message?) {
        throw PlatformException(code: 'speech', message: message);
      }
      return null;
    });
    addTearDown(() => _messenger.setMockMethodCallHandler(_channel, null));
  }

  static const _channel = MethodChannel('flawlezz/voice');
  TestDefaultBinaryMessenger get _messenger =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  final refuse = <String, String>{};

  /// Calls that wait here before they answer.
  final hold = <String, Completer<void>>{};
  final calls = <MethodCall>[];

  /// What reached the microphone and the voice. Getting ready does neither.
  List<String> get methods => [
    for (final call in calls)
      if (call.method != 'prepare') call.method,
  ];

  /// The arguments of the last start or speak.
  Map<Object?, Object?> get opened =>
      calls
              .lastWhere((c) => c.method == 'start' || c.method == 'speak')
              .arguments
          as Map<Object?, Object?>;

  Future<void> emit(
    String method, {
    Map<String, Object> data = const {},
    int? id,
  }) => _messenger.handlePlatformMessage(
    _channel.name,
    _channel.codec.encodeMethodCall(
      MethodCall(method, {'id': id ?? opened['id'], ...data}),
    ),
    (_) {},
  );

  /// Speech recognition is arriving, from 0 to 1.
  Future<void> download(double fraction, {int? size}) =>
      emit('progress', id: 0, data: {'fraction': fraction, 'size': ?size});

  Future<void> hear(String text, {int? id}) =>
      emit('transcript', data: {'text': text}, id: id);
}
