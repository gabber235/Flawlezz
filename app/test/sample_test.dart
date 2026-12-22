import 'package:flutter_test/flutter_test.dart';
import 'package:learner/main.dart';
import 'package:learner_ui/lesson.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a laptop shows every answer beside the illustration', (t) async {
    t.view
      ..physicalSize = const Size(1280, 720)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const Learner(auth: null));
    await t.tap(find.text('Try an offline lesson'));
    await t.pumpAndSettle();
    final last = find.text('Six times as tall');
    expect(last.hitTestable(), findsOneWidget);
    expect(t.getTopLeft(last).dx, greaterThan(640));
  });

  testWidgets('a second miss works through the step before moving on', (
    t,
  ) async {
    await t.pumpWidget(const Learner(auth: null));
    expect(find.text('Measure a tree with its shadow'), findsOneWidget);
    await t.ensureVisible(find.text('Try an offline lesson'));
    await t.tap(find.text('Try an offline lesson'));
    await t.pumpAndSettle();
    for (final wrong in ['6', '3']) {
      await t.enterText(find.byType(TextField), wrong);
      await t.testTextInput.receiveAction(TextInputAction.send);
      await t.pumpAndSettle();
    }
    expect(find.textContaining('2 ÷ 1 = 2'), findsOneWidget);
    expect(find.textContaining('how tall is the tree'), findsOneWidget);
    expect(find.textContaining('Exactly'), findsNothing);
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

      await tap(find.text('Try an offline lesson'));
      expect(find.text('Offline lesson'), findsOneWidget);
      await answer('3');
      expect(find.textContaining('2 divided by 1'), findsOneWidget);
      await tap(find.text('Twice as tall'));
      expect(
        t.widget<TextField>(find.byType(TextField)).controller!.text,
        'Twice as tall',
      );
      await tap(find.byTooltip('Send answer'));
      expect(find.textContaining('how tall is the tree'), findsOneWidget);
      await answer('12 metres');
      expect(
        find.bySemanticsLabel(r'\frac{2}{1} = \frac{12}{6}'),
        findsOneWidget,
      );
      await answer('1,5 m');
      expect(find.byType(TextField), findsNothing);
      await tap(find.text('Notebook'));
      expect(
        find.bySemanticsLabel(r'\frac{2}{1} = \frac{12}{6}'),
        findsOneWidget,
      );
      await tap(find.text('Turn 1'));
      await tap(find.text('Back to latest'));
      await tap(find.text('Finish lesson'));
      await tap(find.text('Try an offline lesson'));
      expect(
        t.widget<LessonStage>(find.byType(LessonStage)).exchanges,
        hasLength(1),
      );
      await tap(find.byTooltip('Leave lesson'));
      expect(find.text('Try an offline lesson'), findsOneWidget);
    },
  );
}
