import 'package:flawlezz_widgetbook/lesson_concepts/typed_demo.dart';
import 'package:flawlezz_widgetbook/main.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:visual_kit/visual_kit.dart';

void main() {
  for (final size in [phoneUpright, phoneSideways, desktop]) {
    Future<void> start(WidgetTester tester, {bool interrupt = false}) async {
      tester.view
        ..physicalSize = size.size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        StageTheme(
          palette: StagePalette.day,
          child: TypedDemo(interrupt: interrupt),
        ),
      );
    }

    testWidgets('${size.name}: type, review while streaming and finish', (
      tester,
    ) async {
      await start(tester);
      final field = find.byType(EditableText);
      await tester.enterText(field, '  ');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pump();
      expect(field, findsOneWidget);
      tester.view.viewInsets = FakeViewPadding(
        bottom: size == phoneSideways ? 240 : 320,
      );
      await tester.enterText(field, '  My guess is 45.  ');
      await tester.pumpAndSettle();
      tester.view.resetViewInsets();
      await tester.tap(find.byTooltip('Send answer'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('My guess is 45.'), findsOneWidget);
      expect(find.text('Mark the missed check-ins'), findsOneWidget);
      expect(field, findsNothing);
      await tester.tap(find.text('Notebook'));
      await tester.pump();
      await tester.tap(find.text('Turn 1'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 8));
      expect(find.textContaining('A sender checks in'), findsWidgets);
      await tester.tap(find.text('Back to latest'));
      await tester.pump();
      if (size == desktop) {
        await tester.tap(find.text('Close'));
        await tester.pump();
      }
      expect(find.textContaining('same clock?'), findsOneWidget);
      for (final answer in ['35 seconds', 'One packet might be lost']) {
        await tester.enterText(field, answer);
        await tester.testTextInput.receiveAction(TextInputAction.send);
        await tester.pump(const Duration(seconds: 8));
      }
      await tester.tap(find.text('Start again'));
      await tester.pump();
      expect(find.textContaining('A sender checks in'), findsOneWidget);
    });

    testWidgets('${size.name}: reconnect without resubmitting', (tester) async {
      await start(tester, interrupt: true);
      expect(find.text('Mark the missed check-ins at 15,'), findsOneWidget);
      await tester.tap(find.text('Reconnect'));
      await tester.pump(const Duration(seconds: 8));
      expect(find.textContaining('same clock?'), findsOneWidget);
      await tester.enterText(find.byType(EditableText), 'not sent');
      await tester.tap(find.text('Notebook'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Turn 2'), findsOneWidget);
      expect(find.textContaining('Turn 3'), findsNothing);
      await tester.tap(find.text('Turn 1'));
      await tester.pump();
      await tester.tap(find.text('Back to latest'));
      await tester.pump();
      expect(find.text('not sent'), findsOneWidget);
    });
  }
}
