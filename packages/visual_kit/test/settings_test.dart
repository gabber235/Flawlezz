import 'package:flutter_test/flutter_test.dart';
import 'package:visual_kit/board.dart';
import 'package:visual_kit/visual_kit.dart';

import 'harness.dart';

/// A small scene of nodes, a value and a caption, so each setting is seen
/// with the text and shapes it has to stay calm behind.
Board _sample(String look) => Board(
  Visual(title: 'Setting $look', look: look),
  (f) => Scene(
    caption: 'The $look setting behind a few things and their labels.',
    parts: [
      Diagram(
        things: [
          Node('a', 'Source', sub: 'starts here'),
          Node('b', 'Middle', tone: 'accent'),
          Node('c', 'End', shape: 'round'),
        ],
        links: [Link('a', 'b', label: 'first'), Link('b', 'c')],
      ),
    ],
    values: [Value('Setting', look)],
  ),
);

void main() {
  for (final look in settings.keys) {
    for (final (theme, palette) in [
      ('night', StagePalette.night),
      ('day', StagePalette.day),
    ]) {
      testWidgets('setting $look $theme', (tester) async {
        final board = _sample(look);
        expect(board.check(), isEmpty);
        final c = await pumpPlayer(
          tester,
          spec: board.spec,
          scene: board.build,
          size: desktop,
          palette: palette,
        );
        c.start();
        await play(tester, c, 3.3);
        await expectLater(
          find.byKey(stageKey),
          matchesGoldenFile('goldens/setting-$look-$theme.png'),
        );
        late LayoutReport report;
        await tester.runAsync(() async {
          report = await checkLayout(stageBox(tester), controlsHeight: 0);
        });
        expect(report.problems, isEmpty, reason: '$report');
      });
    }
  }
}
