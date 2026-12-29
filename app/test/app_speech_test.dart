import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learner/app_speech.dart';
import 'package:learner_ui/voice.dart';

const second = speechRate;

/// A tone where someone talks, silence where they pause.
Int16List sound(double seconds, {bool talking = true}) => Int16List.fromList([
  for (var i = 0; i < seconds * second; i++)
    talking ? (math.sin(i / 5) * 9000).round() : 0,
]);

double lengthOf(Uint8List wav) => (wav.length - 44) / 2 / second;

class _Microphone implements Microphone, OpenMicrophone {
  void Function(Int16List)? hear;
  VoidCallback? lost;
  MicrophoneFailure? refuse;
  Completer<void>? asking;
  bool recording = false;
  int closed = 0;
  final turns = <String>[];

  @override
  Future<OpenMicrophone> open(
    void Function(Int16List samples) hear, {
    required VoidCallback lost,
    required bool record,
  }) async {
    turns.add('open');
    await asking?.future;
    if (refuse case final failure?) throw failure;
    this.hear = hear;
    this.lost = lost;
    recording = record;
    return this;
  }

  @override
  Future<VoiceSound?> close() async {
    closed++;
    turns.add('close');
    return recording ? (bytes: Uint8List(3), type: 'audio/mp4') : null;
  }
}

class _Voice implements ReadingVoice {
  VoidCallback? done;
  int stops = 0;
  @override
  void speak(String text, VoidCallback done) => this.done = done;
  @override
  void stop() => stops++;
}

void main() {
  final microphone = _Microphone();
  final sent = <double>[];
  Future<String> Function(Uint8List wav) answer = (_) async => '';
  String? payer;
  VoiceDevice.install(
    AppSpeech(
      microphone: microphone,
      voice: _Voice(),
      write: (wav, who) {
        payer = who;
        sent.add(lengthOf(wav));
        return answer(wav);
      },
    ),
  );
  setUp(() {
    sent.clear();
    microphone
      ..refuse = null
      ..asking = null
      ..turns.clear()
      ..closed = 0;
    answer = (_) async => 'Up the ramp';
  });

  Future<(VoiceController, TextEditingController)> listening(
    WidgetTester tester, {
    bool hears = true,
  }) async {
    final said = SpokenAnswer()
      ..plan(payer: 'trial', hears: hears, written: true);
    final voice = VoiceController(VoiceDevice(), said);
    final draft = TextEditingController();
    addTearDown(voice.dispose);
    await voice.dictate(draft);
    await tester.pump();
    return (voice, draft);
  }

  testWidgets('words appear while talking, and the recording goes along', (
    tester,
  ) async {
    final (voice, draft) = await listening(tester);
    expect(voice.phase, VoicePhase.listening);
    microphone.hear!(sound(2));
    await tester.pump();
    expect(draft.text, 'Up the ramp');
    expect(payer, 'trial');

    answer = (_) async => 'Up the ramp, I think';
    microphone.hear!(sound(1));
    var handed = <VoiceSound>[];
    voice.handOver(() => handed = voice.answer.of(draft.text));
    await tester.pump(const Duration(seconds: 2));
    expect(draft.text, 'Up the ramp, I think');
    expect(handed.single.type, 'audio/mp4');
    expect(voice.phase, VoicePhase.idle);
    expect(microphone.closed, 1);
  });

  testWidgets('words taken out of the answer are not heard either', (
    tester,
  ) async {
    final (voice, draft) = await listening(tester);
    microphone.hear!(sound(2));
    await tester.pump();
    voice.stop();
    await tester.pump(const Duration(seconds: 2));
    expect(voice.answer.of('Well. ${draft.text} And typed'), hasLength(1));
    expect(voice.answer.of('Up the'), isEmpty);
    draft.clear();
    expect(voice.answer.of('Up the ramp'), isEmpty);
  });

  testWidgets('taking out either of two equal words lets go of the voice', (
    tester,
  ) async {
    final said = SpokenAnswer()
      ..plan(payer: 'trial', hears: true, written: true);
    final voice = VoiceController(VoiceDevice(), said);
    final draft = TextEditingController(text: 'yes');
    addTearDown(voice.dispose);
    answer = (_) async => 'yes';
    await voice.dictate(draft);
    await tester.pump();
    microphone.hear!(sound(2));
    await tester.pump();
    voice.stop();
    await tester.pump(const Duration(seconds: 2));
    expect(draft.text, 'yes yes');
    expect(said.of(draft.text), hasLength(1));
    draft.text = 'yes';
    expect(said.of(draft.text), isEmpty);
    // Typing it again does not bring the voice back.
    draft.text = 'yes yes';
    expect(said.of(draft.text), isEmpty);
  });

  testWidgets('a tutor that cannot hear gets no recording', (tester) async {
    final (voice, draft) = await listening(tester, hears: false);
    microphone.hear!(sound(2));
    voice.stop();
    await tester.pump(const Duration(seconds: 2));
    expect(draft.text, 'Up the ramp');
    expect(voice.answer.of(draft.text), isEmpty);
  });

  testWidgets('silence costs nothing', (tester) async {
    final (voice, _) = await listening(tester);
    for (var i = 0; i < 20; i++) {
      microphone.hear!(sound(.5, talking: false));
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(sent, isEmpty);
    voice.stop();
    await tester.pump(const Duration(seconds: 2));
    expect(sent, isEmpty);
    expect(voice.message, 'I didn’t hear anything. Nothing was sent.');
  });

  testWidgets('without the service it stops and sends nothing', (tester) async {
    final (voice, draft) = await listening(tester);
    microphone.hear!(sound(1));
    await tester.pump();
    answer = (_) async => throw TimeoutException('gone');
    for (var i = 0; i < 40; i++) {
      microphone.hear!(sound(1));
      await tester.pump(const Duration(seconds: 1));
    }
    expect(voice.phase, VoicePhase.idle);
    expect(voice.message, contains('couldn’t reach the speech service'));
    expect(draft.text, 'Up the ramp');
    expect(microphone.closed, 1);
  });

  testWidgets('last words that are lost send nothing', (tester) async {
    final (voice, draft) = await listening(tester);
    microphone.hear!(sound(1));
    await tester.pump();
    answer = (_) async => throw TimeoutException('gone');
    microphone.hear!(sound(1));
    var sentOff = false;
    voice.handOver(() => sentOff = true);
    await tester.pump(const Duration(seconds: 5));
    expect(sentOff, isFalse);
    expect(draft.text, 'Up the ramp');
    expect(voice.message, contains('couldn’t capture your last words'));
  });

  testWidgets('a refused microphone says how to go on', (tester) async {
    microphone.refuse = MicrophoneFailure.blocked;
    final (voice, _) = await listening(tester);
    expect(voice.phase, VoicePhase.idle);
    expect(voice.message, MicrophoneFailure.blocked.message);
  });

  testWidgets('giving up during the question leaves the microphone off', (
    tester,
  ) async {
    microphone.asking = Completer();
    final said = SpokenAnswer()
      ..plan(payer: 'trial', hears: true, written: true);
    final voice = VoiceController(VoiceDevice(), said);
    addTearDown(voice.dispose);
    unawaited(voice.dictate(TextEditingController()));
    await tester.pump();
    voice.discard();
    microphone.asking!.complete();
    await tester.pump();
    expect(voice.phase, VoicePhase.idle);
    expect(microphone.closed, 1);
  });

  testWidgets('speaking again waits until the microphone given up on is off', (
    tester,
  ) async {
    microphone.asking = Completer();
    final said = SpokenAnswer()
      ..plan(payer: 'trial', hears: true, written: true);
    final voice = VoiceController(VoiceDevice(), said);
    addTearDown(voice.dispose);
    final draft = TextEditingController();
    unawaited(voice.dictate(draft));
    await tester.pump();
    voice.discard();
    unawaited(voice.dictate(draft));
    await tester.pump();
    microphone.asking!.complete();
    await tester.pump();
    expect(microphone.turns, ['open', 'close', 'open']);
    expect(voice.phase, VoicePhase.listening);
  });

  testWidgets('a microphone lost on the last syllable sends nothing', (
    tester,
  ) async {
    final (voice, draft) = await listening(tester);
    microphone.hear!(sound(1));
    await tester.pump();
    var sentOff = false;
    voice.handOver(() => sentOff = true);
    await tester.pump(const Duration(milliseconds: 100));
    microphone.lost!();
    await tester.pump(const Duration(seconds: 2));
    expect(sentOff, isFalse);
    expect(draft.text, 'Up the ramp');
    expect(voice.message, contains('Microphone disconnected'));
  });

  test('without a way to write speech down there is no speech', () {
    final said = SpokenAnswer();
    final voice = VoiceController(VoiceDevice(), said);
    expect(voice.available, isFalse);
    said.plan(payer: 'anthropic', hears: false, written: false);
    expect(voice.available, isFalse);
    said.plan(payer: 'openrouter', hears: true, written: true);
    expect(voice.available, isTrue);
    voice.dispose();
  });

  test('a long turn becomes final at its pauses, in short pieces', () async {
    final lengths = <double>[];
    var text = '';
    var part = 0;
    final words = LiveWords(
      (wav) async {
        lengths.add(lengthOf(wav));
        return 'part ${part++}';
      },
      (all) => text = all,
      pace: Duration.zero,
    );
    // Half a minute with a pause after every six seconds.
    for (var i = 0; i < 5; i++) {
      for (var j = 0; j < 12; j++) {
        words.add(sound(.5));
        await Future<void>.delayed(Duration.zero);
      }
      words.add(sound(.6, talking: false));
      await Future<void>.delayed(Duration.zero);
    }
    expect(await words.finish(), isTrue);
    expect(lengths.reduce(math.max), lessThan(13));
    // Final parts stay, and the last one ends the text.
    expect('part'.allMatches(text).length, inInclusiveRange(3, 6));
    expect(text, endsWith('part ${part - 1}'));
  });

  test(
    'no word leaves the screen when a long turn is cut at a pause',
    () async {
      // Answers with the seconds it was given, so the text tells how much of
      // the speech is on screen.
      final shown = <double>[];
      final words = LiveWords(
        (wav) async => lengthOf(wav).toStringAsFixed(2),
        (all) => shown.add(
          all.split(' ').fold(0, (sum, part) => sum + double.parse(part)),
        ),
        pace: Duration.zero,
      );
      for (var i = 0; i < 48; i++) {
        words.add(sound(.5, talking: i % 12 != 11));
        await Future<void>.delayed(Duration.zero);
      }
      await words.finish();
      for (var i = 1; i < shown.length; i++) {
        expect(shown[i], greaterThan(shown[i - 1] - .05));
      }
    },
  );

  test('nothing goes online any more after a discard', () async {
    final asked = Completer<String>();
    var requests = 0;
    final said = <String>[];
    final words = LiveWords((wav) {
      requests++;
      return asked.future;
    }, said.add);
    words.add(sound(.3));
    final finished = words.finish();
    words.cancel();
    asked.completeError(Exception('offline'));
    await finished;
    expect(requests, 1);
    expect(said, isEmpty);
  });

  test('a short yes is long enough to be recognized', () async {
    var length = 0.0;
    final words = LiveWords((wav) async {
      length = lengthOf(wav);
      return 'Yes';
    }, (_) {});
    words.add(sound(.3));
    await words.finish();
    expect(length, 1);
  });

  test('a reading voice gets sentences in the right language', () {
    expect(languageOf('Wat gebeurt er met de regel als dat niet zo is?'), 'nl');
    expect(languageOf('What happens to the entry when it is gone?'), 'en');
    expect(languageOf('Was passiert mit der Pflanze und wie ist das?'), 'de');
    expect(languageOf('Photosynthese'), isNull);
    final long = 'one two three four five '.padRight(700, 'six seven ');
    final pieces = sentences('It is 3.5 metres. Why?\nBecause. $long');
    expect(pieces.take(3), ['It is 3.5 metres.', 'Why?', 'Because.']);
    expect(pieces.every((p) => p.length <= 181), isTrue);
    expect(
      pieces.join(' ').replaceAll(RegExp(r'\s+'), ' '),
      'It is 3.5 metres. Why? Because. $long'.trim().replaceAll(
        RegExp(r'\s+'),
        ' ',
      ),
    );
  });
}
