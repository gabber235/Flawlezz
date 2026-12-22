import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Bubble sort',
  steps: [
    'Start',
    'Compare 5 and 2',
    'Compare 8 and 1',
    'Compare 9 and 3',
    'Compare 5 and 1',
    'Compare 8 and 3',
    'Compare 2 and 1',
    'Compare 5 and 3',
    'Sorted',
  ],
  look: 'studio',
);

Scene frame(Frame f) {
  final arrays = [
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
  final swaps = [0, 1, 2, 3, 4, 5, 6, 7, 7];
  final a = arrays[f.step];
  final p = pairs[f.step];

  return Scene(
    caption: [
      'Bubble sort compares neighbours and swaps them when they are out of order. The largest value sinks to the end.',
      'Five is bigger than two, so they swap.',
      'Eight is bigger than one, so they swap.',
      'Nine is bigger than three, so they swap. Nine is now the largest and stays at the end.',
      'Five is bigger than one, so they swap.',
      'Eight is bigger than three, so they swap. Eight joins nine at the end.',
      'Two is bigger than one, so they swap.',
      'Five is bigger than three, so they swap.',
      'No pair is out of order any more. The list reads 1, 2, 3, 5, 8, 9.',
    ][f.step],
    parts: [
      Bars([
        for (var i = 0; i < a.length; i++)
          Bar(
            'n${a[i]}',
            a[i],
            label: '${a[i]}',
            tone: f.step == 8
                ? 'good'
                : p.contains(i)
                    ? 'accent'
                    : 'main',
          ),
      ], max: 10, title: 'The list'),
    ],
    values: [
      Value('Swaps', swaps[f.step]),
      Value('Sorted', f.step == 8 ? 'yes' : 'no'),
    ],
  );
}