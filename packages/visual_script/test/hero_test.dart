// A diagram built around a library subject is composed by the kit: the
// subject left unsized and unplaced is drawn big in the middle, and the
// other things stand in columns either side of it.

import 'package:flutter_test/flutter_test.dart';
import 'package:visual_kit/board.dart' as b;
import 'package:visual_kit/library_io.dart';

void main() {
  final library = loadLibrary('library/entries');

  b.Board heart(List<b.Thing> others) => b.Board(
    b.Visual(title: 'The heart', steps: ['One']),
    (f) => b.Scene(
      caption: 'Blood runs through four chambers.',
      parts: [
        b.Diagram(
          things: [b.Subject('h', 'human-heart'), ...others],
          links: [for (final t in others) b.Link(t.id, 'h')],
        ),
      ],
    ),
    library: library,
  );

  test('an unsized, unplaced subject is the big central hero', () {
    final board = heart([
      b.Node('a', 'Right atrium'),
      b.Node('b', 'Left atrium'),
      b.Node('c', 'Right ventricle'),
      b.Node('d', 'Left ventricle'),
    ]);
    expect(board.check(), isEmpty);
    for (final layout in board.checkLayouts()) {
      final marks = board.resolved(0, const {}, layout).marks;
      final hero = marks.singleWhere((m) => m.kind.name == 'subject');
      final boxes = marks.where((m) => m.kind.name == 'box').toList();
      final heroX = hero.g[0], heroW = hero.g[2];
      // In the middle of the stage, and much bigger than its labels.
      expect((heroX - layout.width / 2).abs(), lessThan(layout.width * .05));
      for (final n in boxes) {
        expect(heroW * hero.g[3], greaterThan(n.g[2] * n.g[3] * 4));
      }
      // Two things on each side, clear of the hero.
      final left = boxes.where((n) => n.g[0] < heroX - heroW / 2).length;
      final right = boxes.where((n) => n.g[0] > heroX + heroW / 2).length;
      expect((left, right), (2, 2));
    }
  });

  test('a single thing beside the hero stands on its right', () {
    final board = heart([b.Node('a', 'Aorta')]);
    expect(board.check(), isEmpty);
    final layout = board.checkLayouts().first;
    final marks = board.resolved(0, const {}, layout).marks;
    final hero = marks.singleWhere((m) => m.kind.name == 'subject');
    final node = marks.singleWhere((m) => m.kind.name == 'box');
    expect(node.g[0], greaterThan(hero.g[0] + hero.g[2] / 2));
  });
}
