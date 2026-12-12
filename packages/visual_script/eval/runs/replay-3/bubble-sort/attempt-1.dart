import 'package:visual/visual.dart';

class _Snap {
  final List<int> arr;
  final List<int> pair;
  final int settled;
  final bool swapped;
  final String caption;
  const _Snap(this.arr, this.pair, this.settled, this.swapped, this.caption);
}

const _snaps = <_Snap>[
  _Snap([2, 5, 8, 1, 9, 3], [5, 2], 0, true, 'Compare 5 and 2. 5 is larger, so swap them.'),
  _Snap([2, 5, 8, 1, 9, 3], [5, 8], 0, false, 'Compare 5 and 8. In order, so no swap.'),
  _Snap([2, 5, 1, 8, 9, 3], [8, 1], 0, true, 'Compare 8 and 1. 8 is larger, so swap them.'),
  _Snap([2, 5, 1, 8, 9, 3], [8, 9], 0, false, 'Compare 8 and 9. In order, so no swap.'),
  _Snap([2, 5, 1, 8, 3, 9], [9, 3], 1, true, 'Compare 9 and 3. Swap; 9 is in its final place.'),
  _Snap([2, 5, 1, 8, 3, 9], [2, 5], 1, false, 'Compare 2 and 5. In order, so no swap.'),
  _Snap([2, 1, 5, 8, 3, 9], [5, 1], 1, true, 'Compare 5 and 1. 5 is larger, so swap them.'),
  _Snap([2, 1, 5, 8, 3, 9], [5, 8], 1, false, 'Compare 5 and 8. In order, so no swap.'),
  _Snap([2, 1, 5, 3, 8, 9], [8, 3], 2, true, 'Compare 8 and 3. Swap; 8 is in its final place.'),
  _Snap([1, 2, 5, 3, 8, 9], [2, 1], 2, true, 'Compare 2 and 1. 2 is larger, so swap them.'),
  _Snap([1, 2, 5, 3, 8, 9], [2, 5], 2, false, 'Compare 2 and 5. In order, so no swap.'),
  _Snap([1, 2, 3, 5, 8, 9], [5, 3], 6, true, 'Compare 5 and 3. Swap. The list is now sorted.'),
];

Visual visual() => Visual(
  title: 'Bubble sort',
  steps: [
    'Pass 1: compare 5, 2', 'Pass 1: compare 5, 8', 'Pass 1: compare 8, 1',
    'Pass 1: compare 8, 9', 'Pass 1: compare 9, 3', 'Pass 2: compare 2, 5',
    'Pass 2: compare 5, 1', 'Pass 2: compare 5, 8', 'Pass 2: compare 8, 3',
    'Pass 3: compare 2, 1', 'Pass 3: compare 2, 5', 'Pass 3: compare 5, 3',
  ],
);

Scene frame(Frame f) {
  final s = _snaps[f.step];
  var swaps = 0;
  for (var i = 0; i <= f.step; i++) {
    if (_snaps[i].swapped) swaps++;
  }
  final bars = <Bar>[];
  for (var i = 0; i < s.arr.length; i++) {
    final v = s.arr[i];
    final tone = i >= s.arr.length - s.settled
        ? 'good'
        : s.pair.contains(v)
            ? 'accent'
            : 'main';
    bars.add(Bar('v$v', v.toDouble(), label: '$v', tone: tone));
  }
  return Scene(
    caption: s.caption,
    parts: [Bars(bars, max: 9, title: 'Numbers')],
    values: [
      Value('Comparisons', (f.step + 1).toDouble()),
      Value('Swaps', swaps.toDouble()),
    ],
  );
}