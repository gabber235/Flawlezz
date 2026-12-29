import 'dart:async';

import 'package:learner/network_lesson.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learner_ui/conversation.dart';
import 'package:learner_ui/home.dart';
import 'package:learner_ui/home_navigation.dart';
import 'package:learner_ui/lesson.dart';
import 'package:learner_ui/lesson_canvas.dart';
import 'package:learner_ui/study.dart';
import 'package:learner_ui/voice.dart';
import 'package:material_ui/material_ui.dart';

import 'voice_fake.dart';

final _microphone = find.bySemanticsLabel(
  RegExp(r'Turn (on the microphone|the microphone back on)$'),
);
final _overToYou = find.text('Over to you');

const _mac = TargetPlatformVariant({TargetPlatform.macOS});

void main() {
  late FakeSpeech speech;
  late TextEditingController draft;
  late List<String> sent;
  late int left;
  setUp(() {
    speech = FakeSpeech();
    draft = TextEditingController();
    sent = [];
    left = 0;
    addTearDown(draft.dispose);
  });

  Future<void> show(
    WidgetTester t,
    Widget stage, {
    Size size = const Size(1000, 760),
    double text = 1,
  }) async {
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: const Study(true).theme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: true,
            textScaler: TextScaler.linear(text),
          ),
          child: child!,
        ),
        home: stage,
      ),
    );
    await t.pump();
    await t.pump();
  }

  Turn tutor(String text, {int order = 0}) => (
    order: order,
    step: 1,
    speaker: Speaker.tutor,
    text: text,
    picture: null,
    material: null,
    streaming: false,
    question: null,
    activity: null,
  );

  Widget home({
    String text = 'What shall we study?',
    VoidCallback? library,
    bool sending = false,
    bool writing = false,
    List<Turn>? turns,
  }) => HomeStage(
    sending: sending,
    writing: writing,
    payment: 'Trial',
    turns: turns ?? [tutor(text)],
    draft: draft,
    proposal: null,
    send: sent.add,
    start: null,
    library: library,
    connections: () {},
  );

  Widget lesson({
    LessonPhase phase = LessonPhase.ready,
    bool canvas = false,
    bool finished = false,
    List<Exchange>? exchanges,
    bool tutorFirst = false,
  }) => LessonStage(
    tutorFirst: tutorFirst,
    payment: 'Trial',
    exchanges:
        exchanges ??
        const [
          (
            order: 0,
            picture: null,
            material: null,
            request: '',
            reply: 'Look at the ball.',
            question: null,
          ),
        ],
    phase: phase,
    draft: draft,
    finished: finished,
    // A canvas that shows no more than the tutor's words.
    canvas: canvas
        ? (_) => ColoredBox(
            color: Colors.teal,
            child: Builder(
              builder: (context) =>
                  SingleChildScrollView(child: LessonCanvas.of(context)!.words),
            ),
          )
        : null,
    send: () => sent.add(draft.text),
    reconnect: () {},
    leave: () => left++,
  );

  final stages = {
    'Home': home,
    'lesson': lesson,
    'canvas': () => lesson(canvas: true),
  };

  testWidgets('a message on its way takes no dictation', (t) async {
    draft.text = 'On its way';
    await show(t, home(sending: true));
    await t.tap(_microphone, warnIfMissed: false);
    await t.pump();
    expect(speech.methods, isEmpty);
    expect(draft.text, 'On its way');
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  for (final MapEntry(key: name, value: stage) in stages.entries) {
    testWidgets('$name hands over on Enter, never on silence', (t) async {
      await show(t, stage());
      await t.tap(_microphone);
      await t.pump();
      expect(find.textContaining('Listening'), findsOneWidget);
      await speech.hear('it keeps moving');
      await t.pump(const Duration(minutes: 2));
      expect(draft.text, 'it keeps moving');
      expect(sent, isEmpty);

      await t.showKeyboard(find.byType(TextField));
      await t.testTextInput.receiveAction(TextInputAction.send);
      await t.pump();
      expect(speech.methods, ['start', 'stop']);
      expect(sent, isEmpty);
      await speech.hear('it keeps moving forward');
      await speech.emit('ended');
      await t.pump();
      expect(sent, ['it keeps moving forward']);
    }, variant: _mac);

    testWidgets('$name reads the tutor aloud and stops', (t) async {
      await show(t, stage());
      final button = find.text('Read aloud');
      await t.tap(button);
      await t.pump();
      expect(find.text('Reading aloud'), findsOneWidget);
      expect(
        speech.opened['text'],
        name == 'Home' ? 'What shall we study?' : 'Look at the ball.',
      );
      await t.tap(find.text('Stop'));
      await t.pump();
      expect(speech.methods, ['speak', 'cancel']);
      expect(button, findsOneWidget);
    }, variant: _mac);

    testWidgets('$name fits a narrow window with large text', (t) async {
      await show(t, stage(), size: const Size(360, 640), text: 1.6);
      await t.tap(_microphone);
      await t.pump();
      expect(find.bySemanticsLabel('Discard'), findsOneWidget);
      expect(t.takeException(), isNull);
    }, variant: _mac);

    testWidgets('$name has no speech controls elsewhere', (t) async {
      await show(t, stage());
      expect(_microphone, findsNothing);
      expect(find.text('Read aloud'), findsNothing);
      expect(find.bySemanticsLabel('Read aloud'), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
  }

  testWidgets('a narrow Home keeps its empty answer on one line', (t) async {
    await show(t, home());
    final wide = t.getSize(find.byType(TextField)).height;
    await show(t, home(), size: const Size(400, 700));
    expect(t.getSize(find.byType(TextField)).height, wide);
    expect(_microphone, findsOneWidget);
  }, variant: _mac);

  for (final MapEntry(key: name, value: stage) in stages.entries) {
    testWidgets('$name shows the newest dictated words', (t) async {
      await show(t, stage());
      await t.tap(_microphone);
      await t.pump();
      await speech.hear('and then it keeps moving along ' * 40);
      await t.pump();
      await t.pump();
      final field = Scrollable.of(
        t.element(
          find
              .descendant(
                of: find.byType(EditableText),
                matching: find.byType(CompositedTransformTarget),
              )
              .first,
        ),
      ).position;
      expect(field.maxScrollExtent, greaterThan(0));
      expect(field.pixels, field.maxScrollExtent);
    }, variant: _mac);
  }

  for (final MapEntry(key: name, value: stage) in stages.entries) {
    testWidgets('$name stays usable during a long warm-up', (t) async {
      final ready = speech.hold['prepare'] = Completer();
      await show(t, stage());
      expect(speech.calls, isEmpty);
      await t.tap(_microphone);
      await t.pump();
      expect(find.text('Turning on the microphone…'), findsOneWidget);
      await t.pump(const Duration(seconds: 2));
      expect(find.textContaining('Getting ready to listen'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);

      ready.complete();
      await t.pump();
      expect(find.text('Microphone ready. Tap to speak.'), findsOneWidget);
      expect(speech.methods, isEmpty);
      await t.tap(_microphone);
      await t.pump();
      expect(find.textContaining('Listening'), findsOneWidget);
    }, variant: _mac);

    testWidgets('$name can type and send during a warm-up', (t) async {
      final ready = speech.hold['prepare'] = Completer();
      await show(t, stage());
      await t.tap(_microphone);
      await t.pump();
      await t.enterText(find.byType(TextField), 'Typed instead');
      await t.pump();
      await t.tap(find.byIcon(Icons.arrow_upward_rounded));
      await t.pump();
      expect(sent, ['Typed instead']);
      ready.complete();
      await t.pump();
      expect(speech.methods, isEmpty);
      expect(find.textContaining('Microphone ready'), findsNothing);
    }, variant: _mac);

    testWidgets('$name offers no language or pop-up for speech', (t) async {
      await show(t, stage());
      expect(find.text('EN'), findsNothing);
      for (final icon in [Icons.mic_none_rounded, Icons.volume_up_outlined]) {
        expect(
          find.ancestor(of: find.byIcon(icon), matching: find.byType(Tooltip)),
          findsNothing,
        );
      }
    }, variant: _mac);
  }

  testWidgets('the first download tells how far it is', (t) async {
    final ready = speech.hold['prepare'] = Completer();
    await show(t, home());
    await t.tap(_microphone);
    await t.pump();
    await speech.download(.425);
    await t.pump();
    expect(find.textContaining('recognition: 42%.'), findsOneWidget);
    await t.pump(const Duration(seconds: 2));
    await speech.download(.9, size: 2700000000);
    await t.pump();
    expect(find.textContaining('recognition: 90% of 2.7 GB.'), findsOneWidget);
    await speech.download(1);
    await t.pump();
    expect(find.textContaining('Getting ready to listen'), findsOneWidget);
    ready.complete();
    await t.pump();
    expect(find.text('Microphone ready. Tap to speak.'), findsOneWidget);
  }, variant: _mac);

  testWidgets('a warm-up can be cancelled', (t) async {
    speech.hold['prepare'] = Completer();
    await show(t, home());
    await t.tap(_microphone);
    await t.pump(const Duration(seconds: 2));
    await t.pump();
    await t.tap(find.text('Cancel'));
    await t.pump();
    expect(find.textContaining('Getting ready to listen'), findsNothing);
    expect(speech.methods, ['cancel']);
  }, variant: _mac);

  testWidgets('a refused microphone shows why until dismissed', (t) async {
    speech.refuse['start'] = 'Allow the microphone in System Settings.';
    await show(t, home());
    await t.tap(_microphone);
    await t.pump();
    expect(find.text(speech.refuse['start']!), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Dismiss'));
    await t.pump();
    expect(find.text(speech.refuse['start']!), findsNothing);
  }, variant: _mac);

  testWidgets('leaving Home for a book turns the microphone off', (t) async {
    var opened = 0;
    await show(t, home(library: () => opened++));
    await t.tap(_microphone);
    await t.pump();
    await t.tap(find.byIcon(Icons.attach_file_rounded));
    expect(opened, 1);
    expect(speech.methods, ['start', 'stop']);
  }, variant: _mac);

  testWidgets('a page over the lesson turns the microphone off', (t) async {
    await show(t, lesson());
    await t.tap(_microphone);
    await t.pump();
    t
        .state<NavigatorState>(find.byType(Navigator))
        .push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
    await t.pumpAndSettle();
    expect(speech.methods, ['start', 'stop']);
  }, variant: _mac);

  testWidgets('the permission question may take the focus', (t) async {
    final permission = speech.hold['start'] = Completer();
    await show(t, home());
    await t.tap(_microphone);
    await t.pump();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    permission.complete();
    await t.pump();
    expect(find.textContaining('Listening'), findsOneWidget);

    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    expect(speech.methods, ['start', 'stop']);
    await speech.hear('The last words');
    await speech.emit('ended');
    await t.pump();
    expect(draft.text, 'The last words');
    expect(find.textContaining('left Flawlezz'), findsOneWidget);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  }, variant: _mac);

  for (final MapEntry(key: name, value: stage) in stages.entries) {
    testWidgets('$name stops listening under a dialog', (t) async {
      await show(t, stage());
      await t.tap(_microphone);
      await t.pump();
      unawaited(
        showDialog<void>(
          context: t.element(find.byType(TextField)),
          builder: (_) => const AlertDialog(title: Text('Leave?')),
        ),
      );
      await t.pumpAndSettle();
      expect(speech.methods, ['start', 'stop']);
      // The last words are still written down, and nothing is sent.
      await speech.hear('the last words');
      await speech.emit('ended');
      await t.pump();
      expect(draft.text, 'the last words');
      expect(sent, isEmpty);
    }, variant: _mac);

    testWidgets('$name stops writing when its draft is replaced', (t) async {
      await show(t, stage());
      await t.tap(_microphone);
      await t.pump();
      final old = draft;
      draft = TextEditingController(text: 'Another draft');
      addTearDown(draft.dispose);
      await show(t, stage());
      await speech.hear('too late');
      expect((old.text, draft.text), ('', 'Another draft'));
      expect(speech.methods, ['start', 'cancel']);
    }, variant: _mac);

    for (final (size, text) in const [
      (Size(1000, 300), 1.0),
      (Size(360, 420), 1.0),
      (Size(360, 640), 2.0),
      (Size(320, 480), 2.0),
    ]) {
      testWidgets('$name keeps its status over long dictation '
          '(${size.width}x${size.height}, text $text)', (t) async {
        await show(t, stage(), size: size, text: text);
        await t.tap(_microphone);
        await t.pump();
        await speech.hear('and then it keeps moving along ' * 20);
        await t.pump();
        final discard = text > 1
            ? find.bySemanticsLabel('Discard')
            : find.text('Discard');
        final before = t.getCenter(discard);
        await t.drag(find.byType(TextField), const Offset(0, 200));
        await t.pump();
        expect(t.getCenter(discard), before);
        expect(find.textContaining('Listening').hitTestable(), findsOneWidget);
        await t.tap(discard);
        await t.pump();
        expect(draft.text, isEmpty);
        expect(t.takeException(), isNull);
      }, variant: _mac);
    }
  }

  for (final MapEntry(key: name, value: stage) in stages.entries) {
    Future<void> speak(WidgetTester t, String words) async {
      await t.tap(_microphone);
      await t.pump();
      await speech.hear(words);
      await t.pump();
    }

    testWidgets('$name hands over in one press, with the last words', (
      t,
    ) async {
      await show(t, stage());
      await speak(t, 'it falls because');
      await t.pump(const Duration(minutes: 2));
      expect(sent, isEmpty);

      await t.tap(_overToYou);
      await t.pump();
      expect(find.text('Getting your last words…'), findsOneWidget);
      expect(sent, isEmpty);
      await speech.hear('it falls because of gravity');
      await speech.emit('ended');
      await t.pump();
      expect(sent, ['it falls because of gravity']);
      expect(speech.methods, ['start', 'stop']);
    }, variant: _mac);

    testWidgets('$name hands nothing over without words', (t) async {
      draft.text = 'Typed before';
      await show(t, stage());
      await t.tap(_microphone);
      await t.pump();
      await t.tap(_overToYou);
      await speech.emit('ended');
      await t.pump();
      expect(
        find.text('I didn’t hear anything. Nothing was sent.'),
        findsOneWidget,
      );
      expect(sent, isEmpty);
      expect(draft.text, 'Typed before');
    }, variant: _mac);

    testWidgets('$name hands nothing over after a failure, an edit or '
        'Discard', (t) async {
      await show(t, stage());
      await speak(t, 'one');
      await t.tap(_overToYou);
      await speech.emit('error', data: {'message': 'It broke.'});
      await t.pump();
      expect(sent, isEmpty);
      expect(draft.text, 'one');

      await speak(t, 'two');
      await t.tap(_overToYou);
      await t.pump();
      await t.enterText(find.byType(TextField), 'changed');
      await t.pump();
      expect(sent, isEmpty);
      expect(draft.text, 'changed');

      await speak(t, 'three');
      await t.tap(_overToYou);
      await t.pump();
      await t.tap(find.text('Discard'));
      await speech.emit('ended');
      await t.pump();
      expect(sent, isEmpty);
      expect(draft.text, 'changed');
    }, variant: _mac);

    testWidgets('$name pauses, keeps the words and goes on', (t) async {
      await show(t, stage());
      await speak(t, 'first thought');
      await t.tap(find.text('Pause'));
      await speech.emit('ended');
      await t.pump();
      expect(sent, isEmpty);
      expect(_overToYou, findsOneWidget);

      await t.tap(find.text('Keep talking'));
      await t.pump();
      await speech.hear('and a second');
      await t.pump();
      expect(draft.text, 'first thought and a second');
      await t.tap(_overToYou);
      await speech.emit('ended');
      await t.pump();
      expect(sent, ['first thought and a second']);
    }, variant: _mac);

    testWidgets('$name forgets that it was spoken once it is emptied', (
      t,
    ) async {
      await show(t, stage());
      await speak(t, 'a thought');
      await t.tap(find.text('Pause'));
      await speech.emit('ended');
      await t.pump();
      expect(find.text('Keep talking'), findsOneWidget);
      await t.enterText(find.byType(TextField), '');
      await t.pump();
      await t.enterText(find.byType(TextField), 'typed');
      await t.pump();
      expect(find.text('Keep talking'), findsNothing);
    }, variant: _mac);

    testWidgets('$name keeps the focus of the answer while keys move', (
      t,
    ) async {
      await show(t, stage());
      await t.showKeyboard(find.byType(TextField));
      final before = t.state(find.byType(EditableText));
      await speak(t, 'a thought');
      expect(t.state(find.byType(EditableText)), same(before));
      expect((before as EditableTextState).widget.focusNode.hasFocus, isTrue);
    }, variant: _mac);
  }

  group('the reply to', () {
    Exchange turn(int order, String reply) => (
      order: order,
      picture: null,
      material: null,
      request: '',
      reply: reply,
      question: null,
    );

    Future<void> answer(WidgetTester t, {required bool aloud}) async {
      await show(t, lesson(canvas: true));
      if (aloud) {
        await t.tap(_microphone);
        await t.pump();
        await speech.hear('gravity');
        await t.pump();
        await t.tap(_overToYou);
        await speech.emit('ended');
      } else {
        await t.enterText(find.byType(TextField), 'gravity');
        await t.pump();
        await t.tap(find.byIcon(Icons.arrow_upward_rounded));
      }
      await t.pump();
      expect(sent, ['gravity']);
      draft.clear();
      speech.calls.clear();
    }

    Future<void> reply(WidgetTester t, int order, String text) async {
      final turns = [turn(0, 'Look at the ball.'), turn(order, text)];
      await show(
        t,
        lesson(canvas: true, phase: LessonPhase.writing, exchanges: turns),
      );
      expect(speech.methods, isNot(contains('speak')));
      await show(t, lesson(canvas: true, exchanges: turns));
    }

    testWidgets('a spoken answer is read aloud once', (t) async {
      await answer(t, aloud: true);
      await reply(t, 1, 'What pulls it?');
      expect(speech.methods, ['speak']);
      expect(speech.opened['text'], 'What pulls it?');
      await speech.emit('ended');
      await t.pump();
      expect(find.text('Reading aloud'), findsNothing);
      await show(t, lesson(canvas: true));
      expect(speech.methods, ['speak']);
    }, variant: _mac);

    testWidgets('spoken words on Home is read aloud once it is complete', (
      t,
    ) async {
      await show(t, home());
      await t.tap(_microphone);
      await t.pump();
      await speech.hear('Gravity');
      await t.pump();
      await t.tap(_overToYou);
      await speech.emit('ended');
      await t.pump();
      expect(sent, ['Gravity']);
      draft.clear();
      final turns = [
        tutor('What shall we study?'),
        tutor('Then let us drop a ball.', order: 1),
      ];
      await show(t, home(turns: turns, writing: true));
      expect(speech.methods, isNot(contains('speak')));
      // Its last words can come with the update that completes it.
      turns.last = tutor('Then let us drop a ball. Ready?', order: 1);
      await show(t, home(turns: [...turns]));
      expect(speech.methods.last, 'speak');
      expect(speech.opened['text'], 'Then let us drop a ball. Ready?');
      await speech.emit('ended');
      await show(t, home(turns: turns));
      expect(speech.methods.where((m) => m == 'speak'), hasLength(1));
    }, variant: _mac);

    testWidgets('a spoken answer that was refused is read aloud after it was '
        'sent again', (t) async {
      await show(t, lesson(canvas: true));
      await t.tap(_microphone);
      await t.pump();
      await speech.hear('gravity');
      await t.pump();
      await t.tap(_overToYou);
      await speech.emit('ended');
      await t.pump();
      // The answer line keeps a refused answer.
      expect(draft.text, 'gravity');
      await t.tap(find.byIcon(Icons.arrow_upward_rounded));
      expect(sent, ['gravity', 'gravity']);
      draft.clear();
      speech.calls.clear();
      await t.pump();
      await reply(t, 1, 'What pulls it?');
      expect(speech.methods, ['speak']);
    }, variant: _mac);

    testWidgets('words handed over after the lesson moved on stays put', (
      t,
    ) async {
      await show(t, lesson(canvas: true));
      await t.tap(_microphone);
      await t.pump();
      await speech.hear('gravity');
      await t.pump();
      await t.tap(_overToYou);
      await t.pump();
      final turns = [
        turn(0, 'Look at the ball.'),
        turn(1, 'Another question?'),
      ];
      await show(t, lesson(canvas: true, exchanges: turns));
      await speech.hear('gravity pulls');
      await speech.emit('ended');
      await t.pump();
      expect(sent, isEmpty);
      expect(draft.text, 'gravity pulls');
    }, variant: _mac);

    for (final spoken in [true, false]) {
      testWidgets('a ${spoken ? 'spoken' : 'typed'} plan opens the lesson '
          '${spoken ? 'aloud' : 'in silence'}', (t) async {
        await show(t, home());
        if (spoken) {
          await t.tap(_microphone);
          await t.pump();
          await speech.hear('gravity');
          await t.pump();
          await t.tap(_overToYou);
          await speech.emit('ended');
        } else {
          await t.enterText(find.byType(TextField), 'gravity');
          await t.pump();
          await t.tap(find.text('Send'));
        }
        await t.pump();
        expect(sent, ['gravity']);
        draft.clear();
        await show(t, const SizedBox());
        speech.calls.clear();
        await show(
          t,
          lesson(
            canvas: true,
            tutorFirst: true,
            phase: LessonPhase.writing,
            exchanges: const [],
          ),
        );
        await show(
          t,
          lesson(
            canvas: true,
            tutorFirst: true,
            exchanges: [turn(0, 'What do you see?')],
          ),
        );
        expect(speech.methods, spoken ? ['speak'] : isEmpty);
      }, variant: _mac);
    }

    testWidgets('a typed answer stays silent', (t) async {
      await answer(t, aloud: false);
      await reply(t, 1, 'What pulls it?');
      expect(speech.methods, isEmpty);
    }, variant: _mac);

    testWidgets('a spoken answer stays silent once reading was stopped', (
      t,
    ) async {
      await answer(t, aloud: true);
      await reply(t, 1, 'What pulls it?');
      await t.tap(find.text('Stop'));
      await t.pump();
      expect(find.text('Read replies aloud'), findsOneWidget);

      sent.clear();
      await answer(t, aloud: true);
      await reply(t, 2, 'And on the moon?');
      expect(speech.methods, isEmpty);
      await t.tap(find.text('Read replies aloud'));
      await t.pump();
      expect(speech.opened['text'], 'And on the moon?');
    }, variant: _mac);

    testWidgets('a spoken answer waits for a learner who speaks', (t) async {
      await answer(t, aloud: true);
      final turns = [turn(0, 'Look at the ball.'), turn(1, 'What pulls it?')];
      await show(
        t,
        lesson(canvas: true, phase: LessonPhase.writing, exchanges: turns),
      );
      await t.tap(_microphone);
      await t.pump();
      await show(t, lesson(canvas: true, exchanges: turns));
      expect(speech.methods, ['start']);
      expect(find.textContaining('Listening'), findsOneWidget);
    }, variant: _mac);
  });

  testWidgets('changing how Home connects turns the microphone off', (t) async {
    final went = <String>[];
    Widget stage({bool interrupted = false}) => HomeStage(
      payment: 'Trial',
      turns: [tutor('Hello')],
      draft: draft,
      proposal: null,
      send: sent.add,
      start: null,
      connections: () {},
      options: const {'other': 'Other key'},
      switchTo: went.add,
      retryReply: interrupted,
      retry: interrupted ? () => went.add('retry') : null,
      manual: interrupted ? () => went.add('manual') : null,
    );
    await show(t, stage());
    await t.tap(_microphone);
    await t.pump();
    t.widget<HomeNavigation>(find.byType(HomeNavigation)).switchTo!('other');
    await speech.emit('ended');
    await show(t, stage(interrupted: true));
    for (final label in ['Try again', 'Start without a plan']) {
      await t.tap(_microphone);
      await t.pump();
      await t.tap(find.text(label));
      await speech.emit('ended');
      await t.pump();
    }
    expect(went, ['other', 'retry', 'manual']);
    expect(speech.methods, [
      for (var i = 0; i < 3; i++) ...['start', 'stop'],
    ]);
  }, variant: _mac);

  testWidgets('leaving takes the last words along, or goes without', (t) async {
    await show(t, lesson());
    Future<void> leave() async {
      await t.tap(_microphone);
      await t.pump();
      await speech.hear('it keeps');
      await t.tap(find.byTooltip('Leave lesson'));
      await t.pump();
      expect(speech.methods.last, 'stop');
      expect(left, 0);
    }

    await leave();
    await speech.hear('it keeps moving');
    await speech.emit('ended');
    await t.pump();
    expect(draft.text, 'it keeps moving');
    expect(left, 1);

    left = 0;
    draft.clear();
    await t.pump();
    await leave();
    await t.pump(VoiceController.parting);
    await t.pump();
    expect(draft.text, 'it keeps');
    expect(left, 1);
    expect(sent, isEmpty);
  }, variant: _mac);

  testWidgets(
    'a canvas that starts leaving turns the microphone off',
    (t) async {
      final canvas = GlobalKey<NetworkLessonState>();
      var left = 0;
      await show(
        t,
        LessonStage(
          payment: 'Trial',
          exchanges: const [
            (
              order: 0,
              picture: null,
              material: null,
              request: '',
              reply: 'Look.',
              question: null,
            ),
          ],
          phase: LessonPhase.ready,
          draft: draft,
          canvas: (_) =>
              NetworkLesson(key: canvas, inLesson: true, leave: () => left++),
          send: () {},
          reconnect: () {},
          leave: () => {},
        ),
      );
      await t.tap(_microphone);
      await t.pump();
      final leaving = canvas.currentState!.finish();
      expect(speech.methods, ['start', 'stop']);
      await t.pump(const Duration(milliseconds: 100));
      expect(left, 0);
      // The last words are still on their way.
      await speech.hear('it keeps moving');
      await speech.emit('ended');
      expect(draft.text, 'it keeps moving');
      await leaving;
      expect(left, 1);
    },
    variant: _mac,
  );

  testWidgets('reading stops when the tutor moves on', (t) async {
    await show(t, home());
    await t.tap(find.text('Read aloud'));
    await t.pump();
    await show(t, home(text: 'Something new'));
    expect(speech.methods, ['speak', 'cancel']);
  }, variant: _mac);

  testWidgets('losing the answer line stops listening and keeps the words', (
    t,
  ) async {
    await show(t, lesson());
    await t.tap(_microphone);
    await t.pump();
    await speech.hear('half an answer');
    // Out of reach, the answer can still be finished.
    await show(t, lesson(phase: LessonPhase.interrupted));
    expect(speech.methods, ['start']);
    await show(t, lesson(phase: LessonPhase.blocked));
    expect(draft.text, 'half an answer');
    expect(speech.methods, ['start', 'cancel']);
  }, variant: _mac);

  testWidgets('a finished canvas can still be read aloud', (t) async {
    await show(t, lesson(canvas: true, finished: true));
    await t.tap(find.text('Read aloud'));
    await t.pump();
    expect(find.text('Reading aloud'), findsOneWidget);
    expect(find.text('Finish lesson'), findsOneWidget);
  }, variant: _mac);
}
