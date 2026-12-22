import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:visual_kit/scenes/projectile.dart';
import 'package:visual_kit/scenes/tcp_slow_start.dart';
import 'package:visual_kit/visual_kit.dart';

import 'harness.dart';

void main() {
  final sizes = {'phone-landscape': phoneLandscape, 'desktop': desktop};
  final palettes = {'night': StagePalette.night, 'day': StagePalette.day};

  for (final MapEntry(key: sizeName, value: size) in sizes.entries) {
    for (final MapEntry(key: light, value: palette) in palettes.entries) {
      testWidgets('tcp slow start, $light, $sizeName', (tester) async {
        final c = await pumpPlayer(
          tester,
          spec: tcpSlowStart,
          scene: tcpSlowStartScene,
          size: size,
          palette: palette,
        );
        c.seek(4);
        await play(tester, c, 1.75);
        await expectLater(
          find.byKey(stageKey),
          matchesGoldenFile('goldens/tcp-slow-start-$light-$sizeName.png'),
        );
      });

      testWidgets('projectile, $light, $sizeName', (tester) async {
        final c = await pumpPlayer(
          tester,
          spec: projectile,
          scene: projectileScene,
          size: size,
          palette: palette,
        );
        // Part 2: 35 degrees has landed beside the flag of part 1; its pair, 55, is still up.
        c.seek(1);
        await play(tester, c, 4.1);
        await expectLater(
          find.byKey(stageKey),
          matchesGoldenFile('goldens/projectile-$light-$sizeName.png'),
        );
      });
    }
  }

  for (final MapEntry(key: light, value: palette) in palettes.entries) {
    for (final (name, spec, scene) in [
      ('tcp-slow-start', tcpSlowStart, tcpSlowStartScene),
      ('projectile', projectile, projectileScene),
    ]) {
      testWidgets('$name chat card, $light', (tester) async {
        const size = Size(400, 260);
        tester.view
          ..physicalSize = size
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final c = SceneController(spec);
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
                      child: VisualCard(controller: c, scene: scene),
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
          matchesGoldenFile('goldens/$name-chat-$light.png'),
        );
      });
    }

    testWidgets('turn sideways prompt, $light', (tester) async {
      await pumpPlayer(
        tester,
        spec: tcpSlowStart,
        scene: tcpSlowStartScene,
        size: const Size(390, 844),
        palette: palette,
      );
      await tester.pump(const Duration(milliseconds: 1500));
      await expectLater(
        find.byKey(stageKey),
        matchesGoldenFile('goldens/turn-sideways-$light.png'),
      );
    });
  }
}
