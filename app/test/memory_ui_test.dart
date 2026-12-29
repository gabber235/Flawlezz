import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learner_ui/memory.dart';
import 'package:learner_ui/memory_ideas.dart';
import 'package:learner_ui/study.dart';
import 'package:material_ui/material_ui.dart';

final today = DateTime(2026, 12, 22, 14);

LearnerMemory memory({int due = 1}) => LearnerMemory(
  goal: 'Pass the networks exam',
  examDate: '2027-01-22',
  helpers: true,
  notes: const [
    (key: 'studies', text: 'Second year of computer networks'),
    (key: 'teaching: pace', text: 'Numbers first, the definition after'),
  ],
  ideas: [
    for (var i = 0; i < 5; i++)
      (
        name: 'idea $i',
        strength: .8 + i * .045,
        due: today.add(Duration(days: i < due ? -1 : i + 1)),
      ),
  ],
);

const empty = LearnerMemory(notes: [], ideas: [], helpers: true);

void main() {
  Future<void> show(
    WidgetTester t,
    LearnerMemory? memory, {
    Size size = const Size(1280, 900),
    bool dark = false,
    bool still = false,
    ValueChanged<String>? review,
  }) async {
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: Study(dark).theme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: still),
          child: child!,
        ),
        home: MemoryStage(
          memory: memory,
          now: () => today,
          back: () {},
          review: review,
          retry: () {},
          change: (_) async => null,
        ),
      ),
    );
  }

  for (final (due, summary) in [
    (0, 'Nothing to review today.'),
    (1, 'One idea is ready to review.'),
    (3, '3 ideas are ready to review.'),
  ]) {
    testWidgets('says that $due ideas are due', (t) async {
      await show(t, memory(due: due), still: true);
      expect(find.text(summary), findsOneWidget);
    });
  }

  testWidgets('due ideas go to the tutor as a request', (t) async {
    final asked = <String>[];
    Future<void> press(String label) async {
      await t.ensureVisible(find.text(label));
      await t.pump();
      await t.tap(find.text(label));
      await t.pump();
    }

    final three = memory(due: 3);
    final names = [for (final idea in three.ideas) idea.name];
    await show(t, three, still: true, review: asked.add);
    await press('Review all due ideas');
    await press('Review this idea');
    expect(asked, [
      'Help me review ${names[0]}, ${names[1]} and ${names[2]}. '
          'Ask me one question at a time.',
      'Help me review “${names[0]}”. Start by asking me a question.',
    ]);
    // One due idea is already the chosen one.
    await show(t, memory(due: 1), still: true, review: asked.add);
    expect(find.text('Review all due ideas'), findsNothing);
    expect(find.text('Review this idea'), findsOneWidget);
  });

  testWidgets('a bird in the picture chooses its idea', (t) async {
    await show(t, memory(), size: const Size(1280, 1400));
    await t.pumpAndSettle();
    final lake = t.getRect(
      find.descendant(
        of: find.byType(IdeaFlock),
        matching: find.byType(AspectRatio),
      ),
    );
    // The last of five birds, which is also the highest.
    final bird = lake.topLeft + const Offset(337.6, 43) * (lake.width / 400);
    final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(bird);
    await t.pumpAndSettle();
    await t.tapAt(bird);
    await t.pumpAndSettle();
    expect(find.textContaining('About 98% chance'), findsOneWidget);
  });

  testWidgets('reduced motion shows the finished page at once', (t) async {
    await show(t, memory(), still: true);
    await t.pump();
    expect(t.binding.hasScheduledFrame, isFalse);
  });

  for (final dark in [false, true]) {
    for (final width in [320.0, 740.0, 1280.0]) {
      testWidgets('an empty memory fits $width, dark: $dark', (t) async {
        await show(t, empty, size: Size(width, 800), dark: dark);
        await t.pumpAndSettle();
        expect(find.textContaining('No notes yet'), findsOneWidget);
        expect(find.byType(QuietLake), findsOneWidget);
      });
    }
  }
}
