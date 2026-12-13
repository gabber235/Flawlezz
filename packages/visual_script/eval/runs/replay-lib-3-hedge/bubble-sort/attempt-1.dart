import 'package:visual/visual.dart';

// Only the comparisons that swap are shown, to stay within 12 steps.

Visual visual() => Visual(
  title: 'Bubble sort',
  steps: [
    'Start',
    'Pass 1: swap 5 and 2',
    'Pass 1: swap 8 and 1',
    'Pass 1: swap 9 and 3',
    'Pass 2: swap 5 and 1',
    'Pass 2: swap 8 and 3',
    'Pass 3: swap 2 and 1',
    'Pass 3: swap 5 and 3',
    'Sorted',
  ],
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
  final pairs = <List<int>>[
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
  final settled = [0, 0, 0, 1, 1, 2, 2, 3, 6];
  final swaps = [0, 1, 2, 3, 4, 5, 6, 7, 7];
  final captions = [
    'Bubble sort walks along the list, comparing neighbours and swapping them when they are out of order.',
    '5 is bigger than 2, so they swap.',
    '8 is bigger than 1, so they swap.',
    '9 is bigger than 3, so they swap. Nine reaches the end.',
    'Second pass: 5 is bigger than 1, so they swap.',
    '8 is bigger than 3, so they swap. Eight joins nine at the end.',
    'Third pass: 2 is bigger than 1, so they swap.',
    '5 is bigger than 3, so they swap.',
    'No pair is out of order, so the list is sorted.',
  ];

  final a = orders[f.step];
  final p = pairs[f.step];
  final s = settled[f.step];

  return Scene(
    caption: captions[f.step],
    parts: [
      Bars(
        [
          for (var i = 0; i < 6; i++)
            Bar(
              'v${a[i]}',
              a[i],
              label: '${a[i]}',
              tone: p.contains(i)
                  ? 'accent'
                  : i >= 6 - s
                      ? 'good'
                      : 'main',
            ),
        ],
        max: 10,
      ),
    ],
    values: [Value('Swaps', swaps[f.step])],
  );
}