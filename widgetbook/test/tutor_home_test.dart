import 'package:flawlezz_widgetbook/tutor_home/home.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:visual_kit/visual_kit.dart';

Future<void> showHome(
  WidgetTester tester, {
  HomeFixture fixture = HomeFixture.returning,
  bool reduced = false,
}) async {
  tester.view
    ..physicalSize = const Size(390, 844)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData.fromView(
        tester.view,
      ).copyWith(disableAnimations: reduced),
      child: StageTheme(palette: StagePalette.day, child: TutorHome(fixture)),
    ),
  );
}

Future<void> press(WidgetTester tester, String label) async {
  final target = find.text(label);
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> say(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(EditableText), text);
  await press(tester, 'Send');
}

void main() {
  testWidgets(
    'a shorter plan stays in chat until Start, then flies to the stage',
    (tester) async {
      await showHome(tester);
      expect(find.text('20 min'), findsOneWidget);
      await say(tester, 'only five minutes today');
      expect(find.text('5 min'), findsOneWidget);
      expect(find.text('20 min'), findsNothing);
      expect(find.text('Start'), findsOneWidget);
      expect(find.text('Back to chat'), findsNothing);
      await tester.ensureVisible(find.text('Start'));
      await tester.tap(find.text('Start'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Start', skipOffstage: false), findsOneWidget);
      expect(find.text('Stage preview · 5 min'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('Start'), findsNothing);
      await press(tester, 'Back to chat');
      expect(find.text('5 min'), findsOneWidget);
    },
  );

  testWidgets(
    'alternatives revise the same proposal and reduced motion skips the flight',
    (tester) async {
      await showHome(tester, reduced: true);
      await press(tester, 'Standard error');
      expect(find.text('10 min'), findsOneWidget);
      await press(tester, 'Confidence intervals');
      expect(find.text('15 min'), findsOneWidget);
      await tester.ensureVisible(find.text('Start'));
      await tester.tap(find.text('Start'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Start'), findsNothing);
      expect(find.text('Stage preview · 15 min'), findsOneWidget);
    },
  );

  for (final decision in ['Accept', 'Dismiss']) {
    testWidgets(
      '$decision survives a fresh chat along with typed preferences',
      (tester) async {
        await showHome(tester);
        await press(tester, decision);
        await say(tester, 'Please slow down');
        await press(tester, 'History');
        await press(tester, 'Fresh chat');
        expect(find.text('Please slow down'), findsNothing);
        expect(find.text('Accept'), findsNothing);
        await press(tester, 'History');
        expect(find.text('One question at a time'), findsWidgets);
        expect(
          find.text('Pictures before formulas'),
          decision == 'Accept' ? findsOneWidget : findsNothing,
        );
      },
    );
  }

  testWidgets('first conversation asks a question before proposing a lesson', (
    tester,
  ) async {
    await showHome(tester, fixture: HomeFixture.newLearner);
    expect(find.text('Accept'), findsNothing);
    await press(tester, 'Statistics');
    expect(find.text('Start'), findsNothing);
    await say(tester, 'Probably different ages');
    expect(find.text('Start'), findsOneWidget);
  });
}
