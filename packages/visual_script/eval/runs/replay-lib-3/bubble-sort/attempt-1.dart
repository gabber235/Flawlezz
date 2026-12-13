import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Bubble sort',
  steps: ['Start', 'Swap 5 and 2', 'Swap 8 and 1', 'Swap 9 and 3', 'Swap 5 and 1', 'Swap 8 and 3', 'Swap 2 and 1', 'Swap 5 and 3', 'Sorted'],
  look: 'studio',
);

Scene frame(Frame f) {
  final orders = [
    [5, 2, 8, 1, 9, 3],
    [2, 5, 8, 1, 9, 3],
    [2, 5, 1, 8, 9, 3],
    [2, 5, 1, 8, 3, 9],
    [2, 1, 5, 8, 3, 9],
    [2, 1, 5, 3, 8, 9],
    [1, 2, 5, 3, 8, 9],
    [1, 2, 3, 5, 8, 9],
    [1, 2, 3, 5, 8, 9],
  ];
  final pairs = [
    <int>[],
    [0, 1],
    [2, 3],
    [4, 5],
    [1, 2],
    [3, 4],
    [0, 1],
    [2, 3],
    <int>[],
  ];
  final swaps = [0, 1, 2, 3, 4, 5, 6, 7, 7];
  final a = orders[f.step];
  final pair = pairs[f.step];
  final done = f.step == 8;

  return Scene(
    caption: [
      'Bubble sort compares neighbouring values and swaps them when they are out of order.',
      'Five is bigger than two, so they swap.',
      'Eight is bigger than one, so they swap.',
      'Nine is bigger than three, so they swap. Nine has bubbled to the end.',
      'Five is bigger than one, so they swap.',
      'Eight is bigger than three, so they swap. Eight has reached its place.',
      'Two is bigger than one, so they swap.',
      'Five is bigger than three, so they swap.',
      'Every neighbouring pair is in order, so the list is sorted.',
    ][f.step],
    parts: [
      Diagram(things: [
        Subject('shelf', 'sorted-bookshelf', at: P(0, 0), size: 3, params: [Param('sorted', f.step / 8)]),
      ]),
      Bars([
        for (var i = 0; i < 6; i++)
          Bar(
            'v${a[i]}',
            a[i],
            label: '${a[i]}',
            tone: done ? 'good' : pair.contains(i) ? 'accent' : 'main',
          ),
      ], max: 9, title: 'Values'),
    ],
    values: [Value('Swaps', swaps[f.step])],
  );
}