import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learner_ui/composition/engine.dart';
import 'package:learner_ui/composition/transfer.dart';
import 'package:learner_ui/composition/transfer/desk.dart';
import 'package:learner_ui/composition/transfer/network_model.dart';
import 'package:learner_ui/composition/transfer/sentence_model.dart';
import 'package:learner_ui/composition/transfer/train_model.dart';
import 'package:learner_ui/composition/transfer/train_scene.dart';
import 'package:learner_ui/study.dart';
import 'package:material_ui/material_ui.dart';

const _long = Duration(seconds: 12);

Future<void> _show(
  WidgetTester t,
  TransferActivity activity, {
  Size size = const Size(1000, 1100),
  bool dark = false,
  bool still = true,
  double text = 1,
}) async {
  t.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: Study(dark).theme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: still,
          textScaler: TextScaler.linear(text),
        ),
        child: child!,
      ),
      home: Scaffold(body: TransferWorkbench(activity: activity)),
    ),
  );
}

Future<void> _tap(WidgetTester t, String label) async {
  await t.ensureVisible(find.text(label));
  await t.pump();
  await t.tap(find.text(label));
  await t.pump();
}

Future<void> _press(WidgetTester t, String tooltip) async {
  await t.ensureVisible(find.byTooltip(tooltip));
  await t.pump();
  await t.tap(find.byTooltip(tooltip));
  await t.pump();
}

/// What a screen reader is told about the picture.
Finder _described(String words) => find.bySemanticsLabel(RegExp(words));

/// Lets a whole reply arrive.
Future<void> _reply(WidgetTester t) async {
  for (var i = 0; i < 4; i++) {
    await t.pump(_long);
  }
}

void main() {
  group('staged replies', () {
    testWidgets('interrupting halfway keeps what landed and nothing follows', (
      t,
    ) async {
      final lesson = TrainLesson()..askAboutBrakes();
      addTearDown(lesson.desk.dispose);
      await t.pump(LessonDesk.thinking);
      expect(lesson.braking, isTrue);
      expect(lesson.desk.said, hasLength(1));

      lesson.desk.interrupt();
      await _reply(t);
      expect(lesson.desk.said, hasLength(1));
      expect(lesson.desk.has('plumb'), isFalse);
      expect(lesson.braking, isTrue);
    });

    testWidgets('a reply waits for a held gesture', (t) async {
      final lesson = TrainLesson();
      addTearDown(lesson.desk.dispose);
      lesson
        ..askAboutBrakes()
        ..desk.beginGesture()
        ..desk.preview({'train': lesson.speedPart(7)});
      await _reply(t);
      expect(lesson.desk.state, TutorState.waiting);
      expect(lesson.braking, isFalse);

      lesson.desk.endGesture();
      expect(lesson.fall.speed, 7);
      expect(lesson.braking, isTrue);
      await _reply(t);
    });

    testWidgets('a distance is not claimed after the speed changed', (t) async {
      final lesson = TrainLesson()..askAboutCurve();
      addTearDown(lesson.desk.dispose);
      await t.pump(LessonDesk.thinking);
      lesson.desk.edit({'train': lesson.speedPart(2)});
      await _reply(t);
      expect(lesson.desk.said, hasLength(1));
      expect(lesson.desk.busy, isFalse);
      expect(lesson.desk.notice, contains('left the rest out'));
    });

    testWidgets('undoing help keeps the learner’s later work', (t) async {
      final lesson = TrainLesson()..askAboutBrakes();
      addTearDown(lesson.desk.dispose);
      await _reply(t);
      lesson.desk
        ..edit({
          'sketch-platform': lesson.prediction(const [
            Offset.zero,
            Offset(1, 1),
          ]),
        })
        ..undoHelp();
      expect(lesson.braking, isFalse);
      expect(lesson.sketch(Viewpoint.platform), hasLength(2));
      expect(lesson.earlierSketch(Viewpoint.platform), isTrue);
    });
  });

  group('a refused undo stays available', () {
    testWidgets('when the tutor built on the learner’s change', (t) async {
      final lesson = SentenceLesson();
      addTearDown(lesson.desk.dispose);
      const corrected = 'Ayer fui al mercado con mi hermana.';
      lesson
        ..type(corrected)
        ..keepVersion(corrected)
        ..recallFirst();
      await _reply(t);

      lesson.desk.undoMine();
      expect(lesson.sentence, corrected);
      expect(lesson.desk.canUndoMine, isTrue);
      lesson.desk
        ..undoHelp()
        ..undoMine();
      expect(lesson.desk.has('recall'), isFalse);
      expect(lesson.sentence, SentenceLesson.first);
    });

    testWidgets('when the learner built on the tutor’s change', (t) async {
      final lesson = TrainLesson()..askAboutBrakes();
      addTearDown(lesson.desk.dispose);
      await _reply(t);
      lesson
        ..brake(false)
        ..desk.undoHelp();
      expect(lesson.desk.canUndoHelp, isTrue);
      lesson.desk.undoMine();
      expect(lesson.braking, isTrue);
      lesson.desk.undoHelp();
      expect(lesson.braking, isFalse);
      expect(lesson.desk.canUndoHelp, isFalse);
    });

    testWidgets('when the change came from an earlier tutor turn', (t) async {
      final lesson = SentenceLesson();
      addTearDown(lesson.desk.dispose);
      const corrected = 'Ayer fui al mercado con mi hermana.';
      lesson
        ..type(corrected)
        ..keepVersion(corrected)
        ..recallFirst();
      await _reply(t);
      lesson.askAboutVersion();
      await _reply(t);
      lesson.desk
        ..undoHelp()
        ..undoMine();
      expect(lesson.sentence, corrected);
      lesson.desk
        ..undoHelp()
        ..undoMine();
      expect(lesson.sentence, SentenceLesson.first);
    });
  });

  group('train', () {
    for (final still in [true, false]) {
      testWidgets(
        'one fall, two views, braking and a return from the ferry (still=$still)',
        (t) async {
          await _show(
            t,
            TransferActivity.train,
            still: still,
            size: still ? const Size(390, 844) : const Size(1100, 850),
          );
          TrainPainter painter() =>
              t
                      .widget<CustomPaint>(
                        find.byWidgetPredicate(
                          (w) => w is CustomPaint && w.painter is TrainPainter,
                        ),
                      )
                      .painter!
                  as TrainPainter;
          Future<void> finish() async {
            await t.pump(const Duration(seconds: 3));
            await t.pump(const Duration(milliseconds: 900));
          }

          await _tap(t, 'Ask');
          await t.pump(const Duration(milliseconds: 500));
          await _tap(t, 'Give me a hint');
          await finish();
          expect(painter().dots, isTrue);
          await _tap(t, 'Drop');
          await finish();
          expect(find.textContaining('3.03 m forward'), findsOneWidget);
          final landed = painter().at;
          await _tap(t, 'Step aboard');
          if (!still) {
            await t.pump(const Duration(milliseconds: 360));
            expect(painter().cameraMix, closeTo(.5, .04));
            expect(painter().at, landed);
          }
          await finish();
          expect(painter().cameraMix, 1);
          await _tap(t, 'Try braking');
          await finish();
          expect(painter().at, 0);
          await _tap(t, 'Drop');
          await finish();
          expect(find.textContaining('0.55 m ahead'), findsOneWidget);
          await _press(t, 'Pin this moment');
          await _tap(t, 'Try a ferry');
          await finish();
          expect(painter().ferry, isTrue);
          expect(painter().pin, isNull);
          await _tap(t, 'Drop');
          await finish();
          expect(find.textContaining('1.82 m forward'), findsOneWidget);
          await _tap(t, 'Step aboard');
          await finish();
          expect(
            find.textContaining('one fall from two places'),
            findsOneWidget,
          );
          await _tap(t, 'Back to train');
          await finish();
          expect(painter().ferry, isFalse);
          expect(painter().pin, isNotNull);
          expect(painter().at, landed);
          expect(find.textContaining('0.55 m ahead'), findsOneWidget);
        },
      );
    }

    testWidgets('questions and gauges name the drop they describe', (t) async {
      final lesson = TrainLesson()..pinAt(.3);
      addTearDown(lesson.desk.dispose);
      lesson
        ..desk.edit({'train': lesson.speedPart(8)})
        ..askAboutCurve(pinned: true);
      await _reply(t);
      expect(lesson.desk.said.last, contains('at 5.0 m/s'));
      expect(lesson.desk.said.last, contains('3.03 m'));
      lesson.askAboutCurve();
      await _reply(t);
      expect(lesson.desk.said.last, contains('at 8.0 m/s'));
      expect(lesson.desk.said.last, contains('4.85 m'));
    });

    testWidgets('looking back leaves today’s setup out of reach', (t) async {
      await _show(t, TransferActivity.train);
      await _press(t, 'Measure something');
      await t.pumpAndSettle();
      await t.tap(find.text('Ball distance'));
      await t.pumpAndSettle();
      await _tap(t, 'Drop');
      await _press(t, 'Pin this moment');
      // A brake reply already on its way must not end the look back.
      await _tap(t, 'Ask');
      await t.pumpAndSettle();
      await _tap(t, 'What if it brakes?');
      await _press(t, 'Look at the pin');
      await _reply(t);
      expect(_described('Your pinned drop'), findsOneWidget);
      expect(find.text('Keep it steady'), findsNothing);
      expect(
        find.textContaining('Ball distance, today', findRichText: true),
        findsOneWidget,
      );
      await _tap(t, 'Ask');
      await t.pumpAndSettle();
      await _tap(t, 'Why does it bend?');
      await _reply(t);
      expect(find.textContaining('In the pinned drop'), findsOneWidget);
      await _tap(t, 'Back to today');
      await _tap(t, 'Ask');
      await t.pumpAndSettle();
      expect(find.text('Keep it steady'), findsOneWidget);
    });

    test('a steady train and its ball agree, a braking one falls behind', () {
      const steady = Fall(speed: 5, braking: 0);
      const braking = Fall(speed: 5, braking: 3);
      final end = steady.duration;
      expect(end, closeTo(.6058, .0001));
      expect(steady.ball(end, Viewpoint.train).dx, 0);
      expect(steady.ball(end, Viewpoint.platform).dx, closeTo(3.029, .001));
      expect(
        braking.ball(end, Viewpoint.platform),
        steady.ball(end, Viewpoint.platform),
      );
      // Half of 3 m/s² over the fall.
      expect(
        braking.ball(end, Viewpoint.train).dx,
        closeTo(1.5 * end * end, 1e-9),
      );
    });

    test('a train that has stopped does not roll backwards', () {
      const slow = Fall(speed: .5, braking: 3);
      expect(slow.carriageSpeed(.5), 0);
      expect(slow.carriage(.5), slow.carriage(.2));
    });

    test('a pin keeps its trial and viewpoint while today moves on', () {
      final lesson = TrainLesson()..pinAt(.3);
      addTearDown(lesson.desk.dispose);
      lesson
        ..brake(true)
        ..watchFrom(Viewpoint.train)
        ..desk.edit({'train': lesson.speedPart(8)});
      final pin = lesson.pin!;
      expect((pin.fall.speed, pin.fall.braking, pin.at), (5, 0, .3));
      expect(pin.view, Viewpoint.platform);
      expect(lesson.desk.number('pin', 'forward'), closeTo(1.5, 1e-9));

      final saved = SceneSession.restore({
        ...sharedDefinitions,
        ...trainDefinitions,
      }, lesson.desk.session.save());
      expect(saved.read('pin', 'forward'), const Quantity(1.5, 'm'));

      lesson.reusePin();
      expect((lesson.fall.speed, lesson.braking), (5, false));
      lesson.desk.undoMine();
      expect((lesson.fall.speed, lesson.braking), (8, true));
    });

    testWidgets('a sketch and pin survive a resize', (t) async {
      await _show(t, TransferActivity.train);
      final scene = find.byKey(const Key('train scene'));
      final wide = t.getRect(scene);
      final ball = wide.topLeft + const Offset(330, 206) * (wide.width / 900);
      final drag = await t.startGesture(ball);
      await drag.moveBy(const Offset(60, 60));
      await drag.moveBy(const Offset(50, 60));
      await drag.up();
      await t.pump();
      expect(_described('Your prediction is drawn'), findsOneWidget);

      await _tap(t, 'Drop');
      expect(
        find.textContaining('farther right than your sketch'),
        findsOneWidget,
      );
      await _press(t, 'Pin this moment');
      expect(_described('A pin marks 0.61 seconds'), findsOneWidget);

      t.view.physicalSize = const Size(375, 812);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(_described('Your prediction is drawn'), findsOneWidget);
      expect(_described('A pin marks 0.61 seconds'), findsOneWidget);
      await _tap(t, 'Aboard');
      expect(_described('Your prediction is drawn'), findsNothing);
      await _press(t, 'Look at the pin');
      expect(_described('Your pinned drop'), findsOneWidget);
      expect(_described('Your prediction is drawn'), findsOneWidget);
    });

    testWidgets('a pin keeps the prediction drawn for it', (t) async {
      await _show(t, TransferActivity.train);
      final scene = find.byKey(const Key('train scene'));
      Future<void> press(LogicalKeyboardKey key) async {
        Focus.of(t.element(scene)).requestFocus();
        await t.pump();
        await t.sendKeyEvent(key);
        await t.pump();
      }

      List<Offset> shown() =>
          (t
                      .widget<CustomPaint>(
                        find.descendant(
                          of: scene,
                          matching: find.byType(CustomPaint),
                        ),
                      )
                      .painter!
                  as TrainPainter)
              .sketch;

      await press(LogicalKeyboardKey.arrowDown);
      final then = shown();
      await _tap(t, 'Drop');
      await _press(t, 'Pin this moment');
      await press(LogicalKeyboardKey.backspace);
      await press(LogicalKeyboardKey.arrowRight);
      final today = shown();
      expect(today, isNot(then));

      await _press(t, 'Look at the pin');
      expect(shown(), then);
      await _tap(t, 'Back to today');
      expect(shown(), today);
    });

    testWidgets('the prediction can be drawn from the keyboard', (t) async {
      await _show(t, TransferActivity.train);
      Focus.of(t.element(find.byKey(const Key('train scene')))).requestFocus();
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await t.pump();
      expect(_described('Your prediction is drawn'), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.backspace);
      await t.pump();
      expect(_described('Your prediction is drawn'), findsNothing);
    });

    testWidgets('a gauge the scene never planned follows the speed', (t) async {
      final lesson = TrainLesson();
      addTearDown(lesson.desk.dispose);
      lesson.desk.edit({
        'gauge': Part('gauge@1', {
          'label': 'Ball',
          'input': const Ref('ball', 'landing'),
        }),
      });
      expect(lesson.desk.text('gauge', 'shown'), '3.03 m');
      lesson.desk.edit({'train': lesson.speedPart(0)});
      expect(lesson.desk.text('gauge', 'shown'), '0.00 m');
    });
  });

  group('sentence', () {
    testWidgets(
      'a checked sentence goes from I to we without losing the text',
      (t) async {
        await _show(t, TransferActivity.sentence);
        Future<void> check(String version) async {
          await t.enterText(find.byKey(const Key('sentence')), version);
          await t.pump();
          await _tap(t, 'Keep');
          await _tap(t, 'Check my version');
          await _reply(t);
        }

        await check('Fui al mercado.');
        expect(find.textContaining('yesterday?'), findsOneWidget);
        expect(find.text('Try the plural'), findsNothing);
        await check('Ayer fui al mercado.');
        await _tap(t, 'Try the plural');
        expect(find.textContaining('tell this as “we”'), findsOneWidget);
        await check('Ayer fuimos al mercado.');
        expect(
          find.textContaining('I went · Ayer fui al mercado.'),
          findsOneWidget,
        );
        expect(find.textContaining('went together'), findsOneWidget);
        await _tap(t, 'Say it aloud');
        await _reply(t);
        expect(find.text('Hand over'), findsOneWidget);
        expect(find.textContaining('went together'), findsNothing);
      },
    );

    test('restarts stay in the comparison', () {
      final restarted = compareWords(
        'Ayer fui al mercado.',
        'Ayer… voy, fui al mercado',
      );
      expect(restarted.missing, isEmpty);
      expect(restarted.extra, ['voy']);
      expect(compareWords('Ayer fui al mercado.', 'Ayer al mercado').missing, [
        'fui',
      ]);
    });

    testWidgets('silence never hands over, and a quiet request still lands', (
      t,
    ) async {
      final lesson = SentenceLesson()
        ..startAttempt()
        ..recallFirst();
      addTearDown(lesson.desk.dispose);
      await t.pump(const Duration(minutes: 5));
      expect(lesson.desk.text('recall', 'text'), SentenceLesson.first);
      expect(lesson.desk.floorHeld, isTrue);
      expect(lesson.desk.has('attempt'), isFalse);

      lesson.askAboutTense();
      await _reply(t);
      expect(lesson.desk.said, isEmpty);
      lesson.desk.releaseFloor();
      expect(lesson.desk.said, hasLength(1));
    });

    testWidgets('written words never support a remark on sound', (t) async {
      final lesson = SentenceLesson()
        ..startAttempt()
        ..handOver('Ayer… voy, fui al mercado', Evidence.transcript);
      addTearDown(lesson.desk.dispose);
      expect(lesson.desk.read('attempt', 'sound'), isA<Problem>());
      expect(lesson.desk.read('attempt', 'length'), isA<Problem>());
      await _reply(t);
      expect(
        lesson.desk.said.join(' '),
        contains('can’t judge how it sounded'),
      );
      expect(lesson.desk.said.join(' '), isNot(contains('beats')));
    });

    testWidgets('an example recording is labelled as not the learner', (
      t,
    ) async {
      await _show(t, TransferActivity.sentence);
      await _tap(t, 'Say it aloud');
      await _press(t, 'Use an example recording');
      expect(find.text('Example, not your voice'), findsOneWidget);
      await _tap(t, 'Hand over');
      await _reply(t);
      expect(find.text('Example, not your voice'), findsOneWidget);
      expect(find.textContaining('In the example recording'), findsOneWidget);
    });

    testWidgets('taking an attempt back stops the reply', (t) async {
      final lesson = SentenceLesson()
        ..startAttempt()
        ..handOver('Ayer fui', Evidence.transcript);
      addTearDown(lesson.desk.dispose);
      expect(lesson.takeBack(), 'Ayer fui');
      await _reply(t);
      expect(lesson.desk.said, isEmpty);
      expect(lesson.desk.floorHeld, isTrue);
    });

    testWidgets('a remark follows its word and says when it is gone', (
      t,
    ) async {
      final lesson = SentenceLesson()..askAboutTense();
      addTearDown(lesson.desk.dispose);
      await _reply(t);
      expect(lesson.remark, (start: 0, end: 4));
      lesson
        ..type('Sí. Ayer fui al mercado.')
        ..keepVersion('Sí. Ayer fui al mercado.');
      expect(lesson.remark, (start: 4, end: 8));
      lesson
        ..type('Hoy voy.')
        ..keepVersion('Hoy voy.');
      expect(lesson.remark, isNull);
      lesson.desk.undoMine();
      expect(lesson.sentence, 'Sí. Ayer fui al mercado.');
      expect(lesson.remark, (start: 4, end: 8));
    });
  });

  group('network', () {
    /// The example sketch, read as machines. It joins laptop and database.
    Future<NetworkLesson> drawn(WidgetTester t) async {
      final lesson = NetworkLesson()
        ..drawExample()
        ..askToRead();
      addTearDown(lesson.desk.dispose);
      await _reply(t);
      return lesson;
    }

    Link direct(NetworkLesson lesson) => lesson.links.firstWhere(
      (link) => link.ends == (from: lesson.from, to: lesson.to),
    );

    testWidgets('a longer bypass defeats the rule but solves the backup task', (
      t,
    ) async {
      final lesson = await drawn(t);
      lesson.removeLink(direct(lesson));
      final first = lesson.route!;
      expect(lesson.report().solved, isTrue);
      void stroke(String id, List<Offset> ink) {
        lesson.desk.beginGesture();
        lesson.endStroke(id, ink);
      }

      for (final x in [340.0, 650.0]) {
        stroke('extra-$x', [
          for (final offset in const [
            Offset(-40, 0),
            Offset(-30, -30),
            Offset(30, -30),
            Offset(40, 0),
            Offset(30, 30),
            Offset(-30, 30),
            Offset(-40, 0),
          ])
            Offset(x, 540) + offset,
        ]);
      }
      stroke('left', const [Offset(170, 400), Offset(340, 540)]);
      stroke('right', const [Offset(650, 540), Offset(825, 390)]);
      expect(lesson.report(backup: first).solved, isFalse);
      stroke('centre', const [Offset(340, 540), Offset(650, 540)]);
      expect(lesson.route, first);
      expect(lesson.report().solved, isFalse);
      expect(lesson.report(backup: first).solved, isTrue);
      lesson.removeLink(
        lesson.links.firstWhere((link) => link.ends.to == first[1]),
      );
      expect(lesson.report(backup: first).solved, isFalse);
    });

    testWidgets('reading a sketch keeps its ink, ids and mistaken line', (
      t,
    ) async {
      final lesson = NetworkLesson()..drawExample();
      addTearDown(lesson.desk.dispose);
      final ink = lesson.ink;
      lesson.askToRead();
      await _reply(t);
      expect(lesson.machines.values.map((m) => m.name), NetworkLesson.roles);
      expect(lesson.links, hasLength(3));
      for (final machine in lesson.machines.values) {
        expect(machine.ink, ink[machine.id]);
      }
      for (final link in lesson.links) {
        expect(link.ink, ink[link.id]);
      }
      expect(lesson.route!.map(lesson.nameOf), ['Laptop', 'Database']);
      // The words leave the discovery to the learner.
      expect(lesson.desk.said.join(' '), isNot(contains('directly')));
    });

    testWidgets('a line pulled loose stays, and joining it repairs the route', (
      t,
    ) async {
      final lesson = await drawn(t);
      final line = direct(lesson);
      const nowhere = Offset(500, 620);
      lesson.desk.beginGesture();
      lesson.dropEnd(line, start: false, at: nowhere);
      expect(lesson.links, hasLength(3));
      expect(lesson.route!.map(lesson.nameOf), NetworkLesson.roles);

      final loose = lesson.links.firstWhere((link) => link.id == line.id);
      expect(loose.ends.to, isNull);
      expect(
        (loose.placed(lesson.machines).last - nowhere).distance,
        lessThan(1),
      );

      lesson.desk.undoMine();
      expect(direct(lesson).id, line.id);
    });

    testWidgets('removing a machine leaves its lines on the sheet', (t) async {
      final lesson = await drawn(t);
      final server = lesson.machines.values.firstWhere(
        (machine) => machine.name == 'Web server',
      );
      lesson
        ..removeLink(direct(lesson))
        ..removeMachine(server);
      expect(lesson.links, hasLength(2));
      expect(lesson.route, isNull);
      expect(lesson.desk.read('route', 'hops'), 'No unbroken line leads there');
      lesson.desk.undoMine();
      expect(lesson.route!.map(lesson.nameOf), NetworkLesson.roles);
    });

    testWidgets('a stroke added while the tutor reads drops the reading', (
      t,
    ) async {
      final lesson = NetworkLesson()
        ..drawExample()
        ..askToRead();
      addTearDown(lesson.desk.dispose);
      lesson.desk.beginGesture();
      lesson.endStroke('late', const [Offset(40, 40), Offset(200, 60)]);
      await _reply(t);
      expect(lesson.hasMachines, isFalse);
      expect(lesson.ink, hasLength(7));
      expect(lesson.desk.notice, contains('left the rest out'));
    });

    testWidgets('clearing during the reply leaves no goal behind', (t) async {
      final lesson = NetworkLesson()
        ..drawExample()
        ..askToRead();
      addTearDown(lesson.desk.dispose);
      await t.pump(LessonDesk.thinking);
      expect(lesson.hasMachines, isTrue);
      lesson.clearSheet();
      await _reply(t);
      expect(lesson.desk.has('goal'), isFalse);
      expect(lesson.empty, isTrue);
      lesson.desk.undoMine();
      expect(lesson.machines, hasLength(3));
      expect(lesson.links, hasLength(3));
    });

    testWidgets('undoing a clear brings the goal back too', (t) async {
      final lesson = await drawn(t);
      lesson.clearSheet();
      expect(lesson.desk.has('goal'), isFalse);
      lesson.desk.undoMine();
      expect(lesson.desk.has('goal'), isTrue);
      expect(lesson.machines, hasLength(3));
    });

    testWidgets('the goal follows a new name and leaves with its machine', (
      t,
    ) async {
      final lesson = await drawn(t);
      String goal() => lesson.desk.text('goal', 'text');
      expect(goal(), '“Laptop” reaches “Database” only through “Web server”.');
      lesson.rename(lesson.machines.values.first, 'Phone');
      expect(goal(), '“Phone” reaches “Database” only through “Web server”.');
      expect(lesson.desk.said.join(' '), isNot(contains('laptop')));

      lesson.removeMachine(lesson.machines.values.first);
      expect(lesson.desk.has('goal'), isFalse);
      lesson.desk.undoMine();
      expect(goal(), startsWith('“Phone”'));
    });

    testWidgets('a hint never quotes a name that has changed', (t) async {
      final lesson = await drawn(t);
      final start = lesson.from!;
      for (final link in lesson.links) {
        if (link.ends.from == start || link.ends.to == start) {
          lesson.removeLink(link);
        }
      }
      expect(lesson.route, isNull);
      lesson
        ..askForHint()
        ..rename(lesson.machines[start]!, 'Phone');
      await _reply(t);
      expect(lesson.desk.said, isEmpty);
      lesson.askForHint();
      await _reply(t);
      expect(lesson.desk.said.single, contains('“Phone”'));
    });

    testWidgets('a packet shows the learner’s route', (t) async {
      await _show(t, TransferActivity.network);
      await _tap(t, 'Use an example');
      await _tap(t, 'Label machines');
      await _reply(t);
      await _tap(t, 'Send');
      expect(
        _described('The packet went Laptop, then Database'),
        findsOneWidget,
      );
    });

    testWidgets('erase one stroke between samples, undo and clear', (t) async {
      await _show(t, TransferActivity.network);
      final sheet = t.getRect(find.byKey(const Key('network sheet')));
      final start = sheet.topLeft + const Offset(95, 95);
      for (final y in [0.0, 130.0]) {
        final drag = await t.startGesture(start + Offset(0, y));
        await drag.moveBy(const Offset(300, 0));
        await drag.up();
        await t.pump();
      }
      expect(_described('2 marks'), findsOneWidget);
      await _tap(t, 'Erase');
      expect(t.getRect(find.byKey(const Key('network sheet'))), sheet);
      await t.tapAt(start + const Offset(150, 0));
      await t.pump();
      expect(_described('1 mark'), findsOneWidget);
      await _tap(t, 'Undo');
      expect(_described('2 marks'), findsOneWidget);
      await _tap(t, 'Clear');
      expect(find.text('Use an example'), findsOneWidget);
      await _tap(t, 'Undo');
      expect(_described('2 marks'), findsOneWidget);
    });

    testWidgets('erasing a connection changes the route and can be undone', (
      t,
    ) async {
      await _show(t, TransferActivity.network);
      await _tap(t, 'Use an example');
      await _tap(t, 'Label machines');
      await _reply(t);
      await _tap(t, 'Erase');
      final sheet = t.getRect(find.byKey(const Key('network sheet')));
      // The direct line bows just below the two lower machines.
      await t.tapAt(
        sheet.topLeft + const Offset(500, 430) * (sheet.width / sheetWidth),
      );
      await t.pump();
      await _tap(t, 'Send');
      expect(
        _described('The packet went Laptop, then Web server, then Database'),
        findsOneWidget,
      );
      await _tap(t, 'Try a backup');
      expect(find.textContaining('goes offline'), findsOneWidget);
      await _tap(t, 'Undo');
      await _tap(t, 'Send');
      expect(find.text('Your backup works.'), findsOneWidget);
      expect(
        _described('The packet went Laptop, then Database'),
        findsOneWidget,
      );
    });

    testWidgets('drawing on the sheet leaves a mark', (t) async {
      await _show(t, TransferActivity.network);
      final sheet = t.getRect(find.byKey(const Key('network sheet')));
      final drag = await t.startGesture(sheet.topLeft + const Offset(90, 90));
      await drag.moveBy(const Offset(80, 10));
      await drag.moveBy(const Offset(80, 10));
      await drag.up();
      await t.pump();
      expect(find.text('Label machines'), findsOneWidget);
    });
  });

  for (final activity in TransferActivity.values) {
    for (final (size, dark, text) in [
      (const Size(320, 640), true, 1.0),
      (const Size(375, 812), false, 1.6),
      (const Size(812, 375), true, 1.0),
      (const Size(1400, 900), false, 1.0),
    ]) {
      testWidgets('$activity fits $size at text scale $text', (t) async {
        await _show(t, activity, size: size, dark: dark, text: text);
        if (activity == TransferActivity.network) {
          await _tap(t, 'Use an example');
          await _tap(t, 'Label machines');
          await _reply(t);
        }
        expect(t.takeException(), isNull);
      });
    }
  }

  testWidgets('leaving during a reply stops its timer', (t) async {
    await _show(t, TransferActivity.train);
    expect(find.textContaining('The tutor is scripted'), findsNothing);
    expect(find.text('What if it brakes?'), findsNothing);
    await _tap(t, 'Ask');
    await t.pumpAndSettle();
    await _tap(t, 'What if it brakes?');
    await t.pumpWidget(const SizedBox());
    await t.pump(_long);
    expect(t.takeException(), isNull);
  });
}
