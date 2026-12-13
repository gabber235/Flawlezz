import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:visual_kit/boards/examples.dart';
import 'package:visual_kit/visual_kit.dart';

import 'harness.dart';

void main() {
  chatCards();
  for (final (name, make) in [
    ('network', networkBoard),
    ('supply', supplyBoard),
    ('props', propsBoard),
    ('rich', richPropsBoard),
  ]) {
    for (final (theme, palette) in [
      ('night', StagePalette.night),
      ('day', StagePalette.day),
    ]) {
      testWidgets('board $name $theme', (tester) async {
        final board = make();
        // The props index is a catalogue, too dense for a phone on purpose.
        if (name != 'props' && name != 'rich') {
          expect(board.check(), isEmpty);
        }
        final c = await pumpPlayer(
          tester,
          spec: board.spec,
          scene: board.build,
          size: desktop,
          palette: palette,
        );
        c.start();
        await play(tester, c, 3.2 * (board.stepCount - 1) + 1);
        for (var i = 1; i < board.stepCount; i++) {
          c.next();
          await play(tester, c, 3.3);
        }
        await expectLater(
          find.byKey(stageKey),
          matchesGoldenFile('goldens/board-$name-$theme.png'),
        );
        late LayoutReport report;
        await tester.runAsync(() async {
          report = await checkLayout(stageBox(tester), controlsHeight: 0);
        });
        if (name != 'rich') expect(report.problems, isEmpty, reason: '$report');
      });
    }
  }
}

/// Boards as small chat cards: no caption, panel or step bar; the parts fill
/// the card.
void chatCards() {
  for (final (light, palette) in [
    ('night', StagePalette.night),
    ('day', StagePalette.day),
  ]) {
    for (final (name, make) in [
      ('network', networkBoard),
      ('supply', supplyBoard),
    ]) {
      testWidgets('board $name chat card, $light', (tester) async {
        const size = Size(400, 260);
        tester.view
          ..physicalSize = size
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final board = make();
        final c = SceneController(board.spec);
        addTearDown(c.dispose);
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xFF000000),
            builder: (context, _) => StageTheme(
              palette: palette,
              child: ColoredBox(
                color: palette.isNight
                    ? const Color(0xFF12112E)
                    : const Color(0xFFF6F4FF),
                child: Center(
                  child: RepaintBoundary(
                    key: stageKey,
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: VisualCard(controller: c, scene: board.build),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await play(tester, c, 1.2);
        await expectLater(
          find.byKey(stageKey),
          matchesGoldenFile('goldens/board-$name-chat-$light.png'),
        );
      });
    }
  }
}
