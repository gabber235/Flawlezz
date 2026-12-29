import 'package:flutter_test/flutter_test.dart';
import 'package:learner_ui/conversation.dart';
import 'package:learner_ui/home.dart';
import 'package:learner_ui/observatory.dart';
import 'package:learner_ui/study.dart';
import 'package:material_ui/material_ui.dart';

Turn turn(
  int order,
  String text, {
  bool mine = false,
  bool streaming = false,
}) => (
  order: order,
  step: mine ? 0 : 1,
  speaker: mine ? Speaker.learner : Speaker.tutor,
  text: text,
  picture: null,
  material: null,
  streaming: streaming,
  question: null,
  activity: null,
);

Future<void> Function(List<Turn> turns, {Proposal? proposal, bool writing})
stage(WidgetTester t, bool still) {
  final draft = TextEditingController();
  addTearDown(draft.dispose);
  return (List<Turn> turns, {Proposal? proposal, bool writing = false}) async {
    await t.pumpWidget(
      MaterialApp(
        theme: const Study(true).theme,
        home: MediaQuery(
          data: MediaQueryData(
            size: const Size(800, 600),
            disableAnimations: still,
          ),
          child: HomeStage(
            payment: 'Weekly credit',
            turns: turns,
            draft: draft,
            proposal: proposal,
            send: (_) {},
            start: () {},
            connections: () {},
            writing: writing,
          ),
        ),
      ),
    );
    await t.pump();
  };
}

void main() {
  const plan = (
    id: 'one',
    pick: (title: 'One tree, two shadows', why: 'Compare noon and sunset.'),
    scope: null,
    minutes: 12,
    alternatives: <Option>[],
  );
  final history = [
    for (var i = 0; i < 5; i++) ...[
      turn(i, 'Question $i', mine: true),
      turn(i, 'Answer $i'),
    ],
    turn(5, 'Try this.\n:::more[Why this lesson?]\nCompare times.\n:::'),
  ];
  final sent = [...history, turn(6, 'Only five minutes', mine: true)];
  final bird = find.byType(TutorBird);

  for (final still in [false, true]) {
    testWidgets(
      'one bird follows the reply without bouncing the transcript (reduced motion: $still)',
      (t) async {
        final show = stage(t, still);
        double line() => t.getTopLeft(find.text('Try this.')).dy;
        double perch() => t.getCenter(bird).dy - line();
        await show(history, proposal: plan);
        await t.pump(const Duration(seconds: 1));
        await t.tap(find.text('Why this lesson?'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 350));
        await t.pump(const Duration(seconds: 1));
        final before = line();
        final start = perch();
        expect(start, closeTo(31, 1));
        final state = t.state(bird);

        await show(sent, writing: true);
        expect(find.text('Compare times.'), findsOneWidget);
        expect(find.text('One tree, two shadows'), findsNothing);
        expect(line(), closeTo(before, 1));
        await t.pump(const Duration(milliseconds: 300));
        final halfway = perch();
        expect(halfway, greaterThan(start));
        await show([...sent, turn(6, 'One sketch', streaming: true)]);
        await t.pump(const Duration(milliseconds: 500));
        expect(line(), closeTo(before, 1));
        final end = perch();
        if (still) {
          expect(halfway, closeTo(end, 1));
        } else {
          expect(halfway, lessThan(end));
        }
        await show([...sent, turn(6, 'One sketch will do.')], proposal: plan);
        var previous = line();
        for (var frame = 0; frame < 40; frame++) {
          await t.pump(const Duration(milliseconds: 16));
          expect(line(), lessThanOrEqualTo(previous + .1));
          if (!still) expect(previous - line(), lessThan(18));
          previous = line();
        }
        expect(line(), lessThan(before));
        expect(bird, findsOneWidget);
        expect(t.state(bird), same(state));
        expect(
          t.getTopLeft(bird).dy,
          closeTo(t.getTopLeft(find.text('One sketch will do.')).dy, 1),
        );
        expect(find.text('Start').hitTestable(), findsOneWidget);
      },
    );

    for (final frame in [16, 200, 700]) {
      testWidgets('a chat that arrives late opens at its end, with a frame '
          'every $frame ms (reduced motion: $still)', (t) async {
        final show = stage(t, still);
        await show([]);
        await t.pump(const Duration(seconds: 1));
        await show(history, proposal: plan);
        for (var time = 0; time < 2100; time += frame) {
          await t.pump(Duration(milliseconds: frame));
        }
        expect(find.text('Start').hitTestable(), findsOneWidget);
      });
    }
  }
}
