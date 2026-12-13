// The kit fixes crowded layouts itself instead of rejecting them: labels move
// out on leader lines or onto chips, things too close are pushed apart and
// shrunk, and links bend around things in their way.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:visual_kit/board.dart' as b;
import 'package:visual_kit/visual_kit.dart';

import 'harness.dart';

b.Board _still(List<b.Part> parts) => b.Board(
  b.Visual(title: 'A still figure'),
  (f) => b.Scene(
    caption: 'A crowded scene the kit has to sort out.',
    parts: parts,
  ),
);

void main() {
  test('a link that would run through a thing bends around it', () {
    final board = _still([
      b.Diagram(
        things: [
          b.Node('a', 'Start', at: b.P(0, 0)),
          b.Node('m', 'In the way', at: b.P(2, 0)),
          b.Node('z', 'End', at: b.P(4, 0)),
        ],
        links: [b.Link('a', 'z', label: 'skips')],
      ),
    ]);
    expect(board.check(), isEmpty);
  });

  test('things too big for the part shrink until none sits on another', () {
    final board = _still([
      b.Diagram(
        things: [
          for (var i = 0; i < 8; i++)
            b.Prop(
              'p$i',
              ['flask', 'router', 'server', 'laptop'][i % 4],
              size: 2.5,
              at: b.P(i % 4, i ~/ 4),
            ),
        ],
      ),
    ]);
    expect(board.check(), isEmpty);
  });

  test('labels with no room beside their thing still find a spot', () {
    final board = _still([
      b.Diagram(
        things: [
          for (var i = 0; i < 16; i++)
            b.Prop(
              'p$i',
              ['flask', 'router', 'server'][i % 3],
              label: 'A rather long label $i',
              at: b.P(i % 4, i ~/ 4),
            ),
        ],
      ),
    ]);
    expect(board.check(), isEmpty);
  });

  testWidgets('a packed row keeps each sub inside its own cell', (
    tester,
  ) async {
    final board = _still([
      b.Diagram(
        things: [
          for (var i = 0; i < 15; i++)
            b.Node('c$i', '${i * 4 + 3}', sub: 'index $i', at: b.P(i, 0)),
        ],
      ),
    ]);
    expect(board.check(), isEmpty);
    await pumpPlayer(
      tester,
      spec: board.spec,
      scene: board.build,
      size: desktop,
      palette: StagePalette.night,
    );
    await tester.pump(const Duration(seconds: 1));
    late LayoutReport report;
    await tester.runAsync(() async {
      report = await checkLayout(stageBox(tester), controlsHeight: 0);
    });
    expect(report.problems, isEmpty, reason: '$report');
  });
}
