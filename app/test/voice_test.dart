import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learner_ui/tutor_reply.dart';
import 'package:learner_ui/voice.dart';
import 'package:learner_ui/voice_text.dart';

import 'voice_fake.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeSpeech speech;
  late TextEditingController draft;
  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    speech = FakeSpeech();
    draft = TextEditingController();
    addTearDown(draft.dispose);
  });

  Future<VoiceController> open() async {
    final voice = VoiceController();
    addTearDown(voice.dispose);
    await pumpEventQueue();
    return voice;
  }

  test('dictation goes in at the caret and keeps what was typed', () async {
    final voice = await open();
    draft.value = const TextEditingValue(
      text: 'I think because of gravity.',
      selection: TextSelection.collapsed(offset: 7),
    );
    await voice.dictate(draft);
    expect(voice.phase, VoicePhase.listening);
    await speech.hear('it');
    await speech.hear('it falls');
    expect(draft.text, 'I think it falls because of gravity.');
    expect(draft.selection.baseOffset, 'I think it falls'.length);

    voice.stop();
    expect(voice.phase, VoicePhase.finishing);
    await speech.hear('it falls down');
    await speech.emit('ended');
    expect(voice.phase, VoicePhase.idle);
    expect(voice.message, isNull);
    expect(draft.text, 'I think it falls down because of gravity.');
    expect(speech.methods, ['start', 'stop']);
  });

  test('an answer cut short is kept, never sent', () async {
    for (final cut in <Future<void> Function(VoiceController)>[
      // Another screen takes the microphone before the last words are in.
      (_) async => (await open()).dictate(TextEditingController()),
      (_) =>
          speech.emit('error', data: {'message': 'Microphone disconnected.'}),
    ]) {
      final voice = await open();
      draft.clear();
      var sent = 0;
      await voice.dictate(draft);
      await speech.hear('it falls because');
      voice.handOver(() => sent++);
      await cut(voice);
      expect(voice.phase, VoicePhase.idle);
      expect(draft.text, 'it falls because');
      expect(sent, 0);
    }
  });

  test('discard restores the draft and ignores late words', () async {
    final voice = await open();
    draft.text = 'Typed';
    await voice.dictate(draft);
    await speech.hear('spoken');
    voice.discard();
    await speech.hear('spoken later');
    expect(draft.text, 'Typed');
    expect(speech.methods, ['start', 'cancel']);
  });

  test('an edit wins over a transcript that arrives later', () async {
    final voice = await open();
    await voice.dictate(draft);
    await speech.hear('fore hundred');
    draft.text = 'four hundred';
    await speech.hear('fore hundred metres');
    expect(draft.text, 'four hundred');
    expect(voice.phase, VoicePhase.idle);
    expect(voice.message, contains('started typing'));
    expect(speech.methods.last, 'cancel');
  });

  test('events of an earlier session are ignored', () async {
    final voice = await open();
    await voice.dictate(draft);
    final old = speech.opened['id']! as int;
    voice.silence();
    await voice.dictate(draft);
    expect(speech.opened['id'], isNot(old));
    await speech.hear('old', id: old);
    await speech.emit('ended', id: old);
    expect(draft.text, isEmpty);
    expect(voice.phase, VoicePhase.listening);
  });

  test('a refused microphone explains itself and keeps the draft', () async {
    speech.refuse['start'] = 'Allow the microphone in System Settings.';
    final voice = await open();
    draft.text = 'Typed';
    await voice.dictate(draft);
    expect(voice.phase, VoicePhase.idle);
    expect(voice.message, 'Allow the microphone in System Settings.');
    expect(draft.text, 'Typed');
  });

  test('an error while listening keeps the words so far', () async {
    final voice = await open();
    await voice.dictate(draft);
    await speech.hear('so far');
    await speech.emit('error', data: {'message': 'Microphone unplugged.'});
    expect(draft.text, 'so far');
    expect(voice.message, 'Microphone unplugged.');
  });

  test('listening that ends by itself says so', () async {
    final voice = await open();
    await voice.dictate(draft);
    await speech.hear('hello');
    await speech.emit('ended');
    expect(voice.message, contains('Listening stopped'));
    expect(draft.text, 'hello');
  });

  test('reading stops before the microphone opens', () async {
    final voice = await open();
    await voice.read('A question');
    expect(voice.reading, isTrue);
    await voice.dictate(draft);
    expect(speech.methods, ['speak', 'cancel', 'start']);
    await voice.read('Never into an open microphone');
    expect(speech.methods.last, 'start');
  });

  test('a second screen takes the device over from the first', () async {
    final first = await open();
    final second = await open();
    await first.read('One');
    await second.read('Two');
    expect(first.phase, VoicePhase.idle);
    expect(second.reading, isTrue);
    // Silencing the screen that lost the device leaves the other alone.
    first.silence();
    expect(speech.methods, ['speak', 'cancel', 'speak']);
  });

  test('disposal turns the microphone off', () async {
    final voice = VoiceController();
    await pumpEventQueue();
    await voice.dictate(draft);
    voice.dispose();
    await speech.hear('too late');
    expect(draft.text, isEmpty);
    expect(speech.methods, ['start', 'cancel']);
  });

  test('a late refusal to cancel leaves the next session alone', () async {
    final voice = await open();
    final answer = speech.hold['cancel'] = Completer();
    await voice.dictate(draft);
    voice.silence();
    speech.refuse['cancel'] = 'The microphone is busy.';
    await voice.dictate(draft);
    answer.complete();
    await pumpEventQueue();
    expect(voice.phase, VoicePhase.listening);
    expect(voice.message, isNull);
    await speech.hear('still here');
    expect(draft.text, 'still here');

    // Without a newer session the learner should know.
    voice.silence();
    await pumpEventQueue();
    expect(voice.message, 'The microphone is busy.');
  });

  test('a late refusal reaches no other screen after a takeover', () async {
    final first = await open();
    final second = await open();
    speech.refuse['cancel'] = 'The microphone is busy.';
    await first.read('One');
    await second.read('Two');
    await pumpEventQueue();
    expect(second.reading, isTrue);
    expect(second.message, isNull);
  });

  test('a tap gets speech ready before it opens the microphone', () async {
    final voice = await open();
    expect(voice.available, isTrue);
    expect(speech.calls, isEmpty);
    await voice.dictate(draft);
    expect(
      [for (final call in speech.calls) call.method],
      ['prepare', 'start'],
    );
    expect(speech.calls.first.arguments, isNull);
    // Until the server says that the tutor hears, nothing is recorded.
    expect(speech.opened, containsPair('record', false));
    voice.silence();
    await voice.read('Waarom?');
    expect(speech.opened.keys, unorderedEquals(['id', 'text']));
  });

  test('a tutor that hears gets the sound of what was sent', () async {
    final voice = await open();
    voice.answer.plan(payer: 'openai', hears: true, written: true);
    await voice.dictate(draft);
    expect(speech.opened, containsPair('record', true));
    await speech.hear('Up the ramp');
    var sent = <VoiceSound>[];
    voice.handOver(() => sent = voice.answer.of(draft.text));
    await speech.hear('Up the ramp, I think');
    await speech.emit(
      'recording',
      data: {
        'bytes': Uint8List.fromList([1, 2]),
        'type': 'audio/mp4',
      },
    );
    await speech.emit('ended');
    expect(sent.single.bytes, [1, 2]);
    expect(voice.answer.of('Something else'), isEmpty);
  });

  for (final (reason, act) in <(String, void Function(VoiceController))>[
    ('switching apps', (voice) => voice.loseFocus()),
    ('hiding the app', (voice) => voice.hide()),
    ('typing', (_) => draft.text = 'Typed meanwhile'),
  ]) {
    test('$reason while getting ready keeps the microphone off', () async {
      final voice = await open();
      final ready = speech.hold['prepare'] = Completer();
      final done = voice.dictate(draft);
      act(voice);
      expect(voice.phase, VoicePhase.preparing);
      ready.complete();
      await done;
      expect(voice.phase, VoicePhase.idle);
      expect(voice.message, contains('ready'));
      expect(speech.methods, isEmpty);
      // The next tap is a deliberate one.
      await voice.dictate(draft);
      expect(voice.phase, VoicePhase.listening);
    });
  }

  test('cancelling gives up on getting ready, also when it is late', () async {
    final voice = await open();
    final ready = speech.hold['prepare'] = Completer();
    final done = voice.dictate(draft);
    voice.discard();
    expect(voice.hasStatus, isFalse);
    expect(speech.methods, ['cancel']);
    ready.complete();
    await done;
    expect(voice.hasStatus, isFalse);
    expect(speech.methods, ['cancel']);
  });

  test('only the last of two attempts to get ready listens', () async {
    final voice = await open();
    final ready = speech.hold['prepare'] = Completer();
    final first = voice.dictate(draft);
    voice.discard();
    final second = voice.dictate(draft);
    ready.complete();
    await Future.wait([first, second]);
    expect(voice.phase, VoicePhase.listening);
    expect(speech.methods, ['cancel', 'start']);
  });

  test('disposal while getting ready never opens the microphone', () async {
    final voice = VoiceController();
    final ready = speech.hold['prepare'] = Completer();
    final done = voice.dictate(draft);
    voice.dispose();
    ready.complete();
    await done;
    expect(speech.methods, isEmpty);
  });

  test('a failure to get ready explains itself and can be retried', () async {
    speech.refuse['prepare'] = 'Speech needs more disk space.';
    final voice = await open();
    await voice.dictate(draft);
    expect(voice.message, 'Speech needs more disk space.');
    expect(speech.methods, isEmpty);
    speech.refuse.clear();
    await voice.dictate(draft);
    expect(voice.phase, VoicePhase.listening);
  });

  test('turning to another app ends listening, not the question', () async {
    final voice = await open();
    final permission = speech.hold['start'] = Completer();
    unawaited(voice.dictate(draft));
    await pumpEventQueue();
    voice.loseFocus();
    expect(voice.phase, VoicePhase.starting);
    permission.complete();
    await pumpEventQueue();
    await speech.hear('words');
    voice.loseFocus();
    voice.hide();
    expect(voice.phase, VoicePhase.finishing);
    expect(speech.methods, ['start', 'stop']);
    // The recognizer is a little behind the speaker.
    await speech.hear('words and the last');
    await speech.emit('ended');
    expect(voice.phase, VoicePhase.idle);
    expect(draft.text, 'words and the last');
    expect(voice.message, contains('left Flawlezz'));
  });

  test('other platforms offer no speech', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    final voice = await open();
    expect(voice.available, isFalse);
    await voice.dictate(draft);
    await voice.read('Text');
    expect(speech.calls, isEmpty);
  });

  test('a reading voice gets words instead of markup', () {
    expect(
      spokenReply(
        '## Falling\n**Drop** the :hand[ball].\n- One\n1. Two\n'
        ':::more[Answer]\nSecret\n:::\n:button[Go on]\nWhat now?',
      ),
      'Falling\n\nDrop the ball.\n\nOne\n\n1. Two\n\nWhat now?',
    );
    expect(
      spokenText(r'So $v = \frac{\Delta x}{t^{2}}$ costs \$5'),
      'So v = (Delta x) / t² costs \$5',
    );
    expect(spokenText(r'$\sqrt{2} \times 90^\circ$'), '√2 × 90°');
  });
}
