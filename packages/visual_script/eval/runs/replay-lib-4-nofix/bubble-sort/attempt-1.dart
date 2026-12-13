import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Bubble sort',
  steps: [
    'Start',
    'Swap 5 and 2',
    'Swap 8 and 1',
    'Swap 9 and 3',
    'Pass 2: swap 5 and 1',
    'Pass 2: swap 8 and 3',
    'Pass 3: swap 2 and 1',
    'Pass 3: swap 5 and 3',
    'Sorted',
  ],
  look: 'studio',
);

Scene frame(Frame f) {
  const orders = <List<int>>[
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
  const pairs = <List<int>>[
    [],
    [0, 1],
    [2, 3],
    [4, 5],
    [1, 2],
    [3, 4],
    [0, 1],
    [2, 3],
    [],
  ];
  const settled = [0, 0, 0, 1, 1, 2, 2, 2, 6];
  const swaps = [0, 1, 2, 3, 4, 5, 6, 7, 7];
  const captions = [
    'Bubble sort compares neighbours and swaps them when they are out of order.',
    'Five is bigger than two, so they swap.',
    'Eight is bigger than one, so they swap.',
    'Nine is bigger than three, so they swap. Nine is now in its final place.',
    'Pass two starts. Five is bigger than one, so they swap.',
    'Eight is bigger than three, so they swap.',
    'Two is bigger than one, so they swap.',
    'Five is bigger than three, so they swap.',
    'A full pass with no swaps: the list is sorted.',
  ];

  final a = orders[f.step];
  final p = pairs[f.step];
  final s = settled[f.step];

  return Scene(
    caption: captions[f.step],
    parts: [
      Bars(
        [
          for (var i = 0; i < a.length; i++)
            Bar(
              'v${a[i]}',
              a[i],
              label: '${a[i]}',
              tone: p.contains(i)
                  ? 'accent'
                  : i >= a.length - s
                      ? 'good'
                      : 'main',
            ),
        ],
        max: 10,
      ),
    ],
    values: [
      Value('Swaps', swaps[f.step]),
      Value('Sorted', f.step == 8 ? 'yes' : 'not yet'),
    ],
  );
}