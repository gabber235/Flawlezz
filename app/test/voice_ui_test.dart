import 'dart:async';

import 'package:learner/network_lesson.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learner_ui/conversation.dart';
import 'package:learner_ui/home.dart';
import 'package:learner_ui/home_navigation.dart';
import 'package:learner_ui/lesson.dart';
import 'package:learner_ui/study.dart';
import 'package:material_ui/material_ui.dart';

import 'voice_fake.dart';

const _mac = TargetPlatformVariant({TargetPlatform.macOS});

void main() {
  late FakeSpeech speech;
  late TextEditingController draft;
  late List<String> sent;
  setUp(() {
    speech = FakeSpeech();
    draft = TextEditingController();
    sent = [];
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

  Turn tutor(String text) => (
    order: 0,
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
  }) => HomeStage(
    sending: sending,
    payment: 'Trial',
    turns: [tutor(text)],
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
  }) => LessonStage(
    payment: 'Trial',
    exchanges: const [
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
    canvas: canvas ? (_) => const ColoredBox(color: Colors.teal) : null,
    send: () => sent.add(draft.text),
    reconnect: () {},
    leave: () {},
  );

  final stages = {
    'Home': home,
    'lesson': lesson,
    'canvas': () => lesson(canvas: true),
  };

  testWidgets('a message on its way takes no dictation', (t) async {
    draft.text = 'On its way';
    await show(t, home(sending: true));
    await t.tap(find.bySemanticsLabel('Dictate'), warnIfMissed: false);
    await t.pump();
    expect(speech.methods, isEmpty);
    expect(draft.text, 'On its way');
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  for (final MapEntry(key: name, value: stage) in stages.entries) {
    testWidgets('$name sends dictated words only on Send', (t) async {
      await show(t, stage());
      await t.tap(find.bySemanticsLabel('Dictate'));
      await t.pump();
      expect(find.textContaining('Listening'), findsOneWidget);
      await speech.hear('it keeps moving');
      await t.pump(const Duration(minutes: 2));
      expect(draft.text, 'it keeps moving');

      // Enter finishes listening first, so the last words can be checked.
      await t.showKeyboard(find.byType(TextField));
      await t.testTextInput.receiveAction(TextInputAction.send);
      await t.pump();
      expect(speech.methods, ['start', 'stop']);
      await speech.hear('it keeps moving forward');
      await speech.emit('ended');
      await t.pump();
      expect(sent, isEmpty);

      await t.enterText(find.byType(TextField), 'It keeps moving forward.');
      await t.pump();
      await t.tap(find.byIcon(Icons.arrow_upward_rounded));
      expect(sent, ['It keeps moving forward.']);
    }, variant: _mac);

    testWidgets('$name reads the tutor aloud and stops', (t) async {
      await show(t, stage());
      final button = name == 'canvas'
          ? find.bySemanticsLabel('Read aloud')
          : find.text('Read aloud');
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
      await t.tap(find.bySemanticsLabel('Dictate'));
      await t.pump();
      expect(find.bySemanticsLabel('Discard'), findsOneWidget);
      expect(t.takeException(), isNull);
    }, variant: _mac);

    testWidgets('$name has no speech controls elsewhere', (t) async {
      await show(t, stage());
      expect(find.bySemanticsLabel('Dictate'), findsNothing);
      expect(find.text('Read aloud'), findsNothing);
      expect(find.bySemanticsLabel('Read aloud'), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
  }

  testWidgets('a narrow Home keeps its empty answer on one line', (t) async {
    await show(t, home());
    final wide = t.getSize(find.byType(TextField)).height;
    await show(t, home(), size: const Size(400, 700));
    expect(t.getSize(find.byType(TextField)).height, wide);
    expect(find.bySemanticsLabel('Send'), findsOneWidget);
  }, variant: _mac);

  for (final MapEntry(key: name, value: stage) in stages.entries) {
    testWidgets('$name shows the newest dictated words', (t) async {
      await show(t, stage());
      await t.tap(find.bySemanticsLabel('Dictate'));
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
      await t.tap(find.bySemanticsLabel('Dictate'));
      await t.pump();
      expect(find.text('Turning on the microphone…'), findsOneWidget);
      await t.pump(const Duration(seconds: 2));
      expect(find.textContaining('Getting ready to listen'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);

      ready.complete();
      await t.pump();
      expect(find.text('Microphone ready. Tap to speak.'), findsOneWidget);
      expect(speech.methods, isEmpty);
      await t.tap(find.bySemanticsLabel('Dictate'));
      await t.pump();
      expect(find.textContaining('Listening'), findsOneWidget);
    }, variant: _mac);

    testWidgets('$name can type and send during a warm-up', (t) async {
      final ready = speech.hold['prepare'] = Completer();
      await show(t, stage());
      await t.tap(find.bySemanticsLabel('Dictate'));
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

  testWidgets('a warm-up can be cancelled', (t) async {
    speech.hold['prepare'] = Completer();
    await show(t, home());
    await t.tap(find.bySemanticsLabel('Dictate'));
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
    await t.tap(find.bySemanticsLabel('Dictate'));
    await t.pump();
    expect(find.text(speech.refuse['start']!), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Dismiss'));
    await t.pump();
    expect(find.text(speech.refuse['start']!), findsNothing);
  }, variant: _mac);

  testWidgets('leaving Home for a book turns the microphone off', (t) async {
    var opened = 0;
    await show(t, home(library: () => opened++));
    await t.tap(find.bySemanticsLabel('Dictate'));
    await t.pump();
    await t.tap(find.byIcon(Icons.attach_file_rounded));
    expect(opened, 1);
    expect(speech.methods, ['start', 'cancel']);
  }, variant: _mac);

  testWidgets('a page over the lesson turns the microphone off', (t) async {
    await show(t, lesson());
    await t.tap(find.bySemanticsLabel('Dictate'));
    await t.pump();
    t
        .state<NavigatorState>(find.byType(Navigator))
        .push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
    await t.pumpAndSettle();
    expect(speech.methods, ['start', 'cancel']);
  }, variant: _mac);

  testWidgets('the permission question may take the focus', (t) async {
    final permission = speech.hold['start'] = Completer();
    await show(t, home());
    await t.tap(find.bySemanticsLabel('Dictate'));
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
      await t.tap(find.bySemanticsLabel('Dictate'));
      await t.pump();
      unawaited(
        showDialog<void>(
          context: t.element(find.byType(TextField)),
          builder: (_) => const AlertDialog(title: Text('Leave?')),
        ),
      );
      await t.pumpAndSettle();
      expect(speech.methods, ['start', 'cancel']);
    }, variant: _mac);

    testWidgets('$name stops writing when its draft is replaced', (t) async {
      await show(t, stage());
      await t.tap(find.bySemanticsLabel('Dictate'));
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
        await t.tap(find.bySemanticsLabel('Dictate'));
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
    await t.tap(find.bySemanticsLabel('Dictate'));
    await t.pump();
    t.widget<HomeNavigation>(find.byType(HomeNavigation)).switchTo!('other');
    await show(t, stage(interrupted: true));
    for (final label in ['Try again', 'Start without a plan']) {
      await t.tap(find.bySemanticsLabel('Dictate'));
      await t.pump();
      await t.tap(find.text(label));
      await t.pump();
    }
    expect(went, ['other', 'retry', 'manual']);
    expect(speech.methods, [
      for (var i = 0; i < 3; i++) ...['start', 'cancel'],
    ]);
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
          leave: () {},
        ),
      );
      await t.tap(find.bySemanticsLabel('Dictate'));
      await t.pump();
      final leaving = canvas.currentState!.finish();
      // The canvas may still be saving here.
      expect(speech.methods, ['start', 'cancel']);
      expect(left, 0);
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
    await t.tap(find.bySemanticsLabel('Dictate'));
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
    await t.tap(find.bySemanticsLabel('Read aloud'));
    await t.pump();
    expect(find.text('Reading aloud'), findsOneWidget);
    expect(find.text('Finish lesson'), findsOneWidget);
  }, variant: _mac);
}
