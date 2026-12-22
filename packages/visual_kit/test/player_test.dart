import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:visual_kit/scenes/tcp_slow_start.dart';
import 'package:visual_kit/visual_kit.dart';

import 'harness.dart';

void main() {
  Future<SceneController> show(WidgetTester tester, {Size size = desktop}) =>
      pumpPlayer(
        tester,
        spec: tcpSlowStart,
        scene: tcpSlowStartScene,
        size: size,
        palette: StagePalette.night,
      );

  testWidgets('the step bar buttons step, pause and seek', (tester) async {
    final c = await show(tester);
    expect(find.bySemanticsLabel('Pause'), findsOneWidget);
    expect(find.text('Round trip 1'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Pause'));
    await tester.pump();
    expect(c.paused, isTrue);
    expect(find.bySemanticsLabel('Play'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Next part'));
    await tester.pump();
    expect(c.shownPart, 1);
    expect(c.paused, isFalse);
    expect(find.text('Round trip 2'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Go to Round trip 6'));
    await tester.pump();
    expect(c.shownPart, 5);

    await tester.tap(find.bySemanticsLabel('Previous part'));
    await tester.pump();
    expect(c.shownPart, 4);
  });

  testWidgets('at the end of a part the main button plays the next one', (
    tester,
  ) async {
    final c = await show(tester);
    await play(tester, c, tcpSlowStart.parts.first.seconds + .1);
    expect(c.finished, isTrue);
    expect(
      find.bySemanticsLabel('Next part'),
      findsNWidgets(2),
      reason: 'the main button now reads Next part too',
    );
    await tester.tap(find.bySemanticsLabel('Next part').first);
    await tester.pump();
    expect(c.part, 1);
  });

  testWidgets('Space plays or pauses, the arrow keys step', (tester) async {
    final c = await show(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(c.paused, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(c.paused, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(c.shownPart, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(c.shownPart, 0);
  });

  testWidgets(
    'dragging the threshold grip changes the input, reports it and replays the round',
    (tester) async {
      final c = await show(tester);
      c.seek(3);
      await play(tester, c, 3);
      expect(
        find.text('drag'),
        findsOneWidget,
        reason: 'the hint shows until the first grab',
      );
      final grip = find.text('16').last;
      await tester.drag(grip, const Offset(0, 60));
      await tester.pump();
      final t = c.input('threshold');
      expect(t, lessThan(16));
      final grab = c.log.whereType<GrabEvent>().single;
      expect(grab.grab, 'threshold');
      expect(grab.before, {'threshold': 16});
      expect(grab.after, {'threshold': t});
      expect(
        c.partTime,
        0,
        reason: 'the round plays again with the new threshold',
      );
      expect(find.text('drag'), findsNothing);
    },
  );

  testWidgets(
    'a phone held upright shows the turn sideways prompt and stops time',
    (tester) async {
      final c = await show(tester, size: const Size(390, 844));
      await tester.pump();
      expect(
        find.text('Turn your phone sideways to see the whole scene'),
        findsOneWidget,
      );
      expect(c.blocked, isTrue);
      final t = c.time;
      c.advance(1);
      expect(c.time, t);
    },
  );

  testWidgets(
    'the chat card opens the visual full screen and back, reporting both',
    (tester) async {
      tester.view
        ..physicalSize = desktop
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final c = SceneController(tcpSlowStart);
      addTearDown(c.dispose);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          builder: (context, _) => Navigator(
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (context, _, _) => StageTheme(
                palette: StagePalette.day,
                child: Center(
                  child: SizedBox(
                    width: 360,
                    child: VisualCard(controller: c, scene: tcpSlowStartScene),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(
        find.byType(StepBar),
        findsNothing,
        reason: 'the chat object has no step bar',
      );
      await tester.tap(find.byType(VisualCard));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(StepBar), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Back to the chat'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(StepBar), findsNothing);
      expect(c.log.whereType<ViewEvent>().map((e) => e.fullScreen), [
        true,
        false,
      ]);
      expect(
        c.log.whereType<StepEvent>().where((e) => e.cause == StepCause.start),
        hasLength(2),
        reason: 'the full screen run reports on the card',
      );
    },
  );
}
