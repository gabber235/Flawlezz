import 'package:flutter_test/flutter_test.dart';
import 'package:learner/main.dart';
import 'package:learner_ui/composition/network/surface.dart';
import 'package:learner_ui/lesson.dart';
import 'package:learner_ui/lesson_notebook.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'the sample starts with a question and editable illustration on the same board',
    (t) async {
      t.view
        ..physicalSize = const Size(1280, 720)
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(const Learner(auth: null));
      await t.tap(find.text('Try a sample lesson'));
      await t.pumpAndSettle();
      expect(find.text('Twice as tall'), findsNothing);
      final last = find.textContaining('How many times as tall');
      expect(last.hitTestable(), findsOneWidget);
      final board = find.byType(DeskSurface);
      expect(t.getRect(board).contains(t.getCenter(last)), isTrue);
      final drawing = t.widget<DeskSurface>(board).take;
      expect(drawing.notes, hasLength(3));
      final count = drawing.ink.length;
      await t.dragFrom(
        t.getRect(board).centerLeft + const Offset(80, 0),
        const Offset(40, 35),
      );
      await t.pumpAndSettle();
      expect(drawing.ink, hasLength(count + 1));
      await t.tap(find.byTooltip('Undo'));
      await t.pumpAndSettle();
      expect(drawing.ink, hasLength(count));
      expect(find.byType(TextField).hitTestable(), findsOneWidget);
      final question = t.getCenter(last);
      final label = find.byKey(Key('note ${drawing.notes.first.id}'));
      final pole = t.getCenter(label);
      await t.tap(find.byTooltip('Move around the desk'));
      await t.pumpAndSettle();
      await t.dragFrom(t.getRect(board).center, const Offset(45, 70));
      await t.pumpAndSettle();
      final moved = t.getCenter(last) - question;
      expect(moved.distance, greaterThan(40));
      expect((t.getCenter(label) - pole - moved).distance, lessThan(.1));
      await t.tap(find.byTooltip('Zoom in'));
      await t.pumpAndSettle();
      expect(
        (t.getCenter(label) - t.getCenter(last)).distance,
        closeTo((pole - question).distance * 1.2, .1),
      );
      await t.tap(find.byTooltip('Show whole drawing'));
      await t.pumpAndSettle();
      expect((t.getCenter(last) - question).distance, lessThan(.1));
    },
  );

  testWidgets('a second miss works through the step before moving on', (
    t,
  ) async {
    await t.pumpWidget(const Learner(auth: null));
    expect(find.text('Measure a tree with its shadow'), findsOneWidget);
    await t.ensureVisible(find.text('Try a sample lesson'));
    await t.tap(find.text('Try a sample lesson'));
    await t.pumpAndSettle();
    for (final wrong in ['6', '3']) {
      await t.enterText(find.byType(TextField), wrong);
      await t.testTextInput.receiveAction(TextInputAction.send);
      await t.pumpAndSettle();
    }
    expect(find.textContaining('2 ÷ 1 = 2'), findsOneWidget);
    expect(find.textContaining('how tall is the tree'), findsOneWidget);
    expect(find.text('The pole is twice as tall as its shadow.'), findsNothing);
    await t.enterText(find.byType(TextField), '8');
    await t.testTextInput.receiveAction(TextInputAction.send);
    await t.pumpAndSettle();
    expect(find.textContaining('6 times 2'), findsOneWidget);
  });

  testWidgets(
    'a complete offline lesson with hints, notebook and a clean restart',
    (t) async {
      await t.pumpWidget(const Learner(auth: null));
      Future<void> tap(Finder target) async {
        await t.ensureVisible(target);
        await t.tap(target);
        await t.pumpAndSettle();
      }

      Future<void> answer(String value) async {
        await t.enterText(find.byType(TextField), value);
        await t.pump();
        await tap(find.byTooltip('Send answer'));
      }

      await tap(find.text('Try a sample lesson'));
      expect(find.text('Offline lesson'), findsOneWidget);
      await answer('3');
      expect(find.textContaining('2 divided by 1'), findsOneWidget);
      await answer('twice');
      expect(find.textContaining('how tall is the tree'), findsOneWidget);
      await answer('12 metres');
      expect(
        find.bySemanticsLabel(r'\frac{2}{1} = \frac{12}{6}'),
        findsOneWidget,
      );
      await answer('1,5 m');
      expect(find.byType(TextField), findsNothing);
      await tap(find.text('Notebook'));
      // A row pairs a question with the answer to it.
      expect(find.textContaining('how tall is the tree'), findsOneWidget);
      expect(find.text('12 metres'), findsOneWidget);
      await tap(
        find
            .descendant(
              of: find.byType(LessonNotebook),
              matching: find.byType(TextButton),
            )
            .first,
      );
      await tap(find.text('Back to current page'));
      await tap(find.text('Finish lesson'));
      await tap(find.text('Try a sample lesson'));
      expect(
        t.widget<LessonStage>(find.byType(LessonStage)).exchanges,
        hasLength(1),
      );
      await tap(find.byTooltip('Leave lesson'));
      expect(find.text('Try a sample lesson'), findsOneWidget);
    },
  );
}
