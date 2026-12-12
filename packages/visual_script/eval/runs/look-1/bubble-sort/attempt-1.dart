import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Bubble sort',
  steps: [
    'Compare 5 and 2',
    'Compare 5 and 8',
    'Compare 8 and 1',
    'Compare 8 and 9',
    'Compare 9 and 3',
    'Compare 2 and 5',
    'Compare 5 and 1',
    'Compare 5 and 8',
    'Compare 8 and 3',
    'Compare 2 and 1',
    'Compare 2 and 5',
    'Compare 5 and 3',
  ],
  look: 'studio',
);

const states = <List<int>>[
  [2, 5, 8, 1, 9, 3],
  [2, 5, 8, 1, 9, 3],
  [2, 5, 1, 8, 9, 3],
  [2, 5, 1, 8, 9, 3],
  [2, 5, 1, 8, 3, 9],
  [2, 5, 1, 8, 3, 9],
  [2, 1, 5, 8, 3, 9],
  [2, 1, 5, 8, 3, 9],
  [2, 1, 5, 3, 8, 9],
  [1, 2, 5, 3, 8, 9],
  [1, 2, 5, 3, 8, 9],
  [1, 2, 3, 5, 8, 9],
];

const pairs = <int>[0, 1, 2, 3, 4, 0, 1, 2, 3, 0, 1, 2];
const swaps = <int>[1, 1, 2, 2, 3, 3, 4, 4, 5, 6, 6, 7];

const captions = <String>[
  'Compare 5 and 2. 5 is bigger, so swap them.',
  'Compare 5 and 8. They are in order, so leave them.',
  'Compare 8 and 1. 8 is bigger, so swap them.',
  'Compare 8 and 9. They are in order.',
  'Compare 9 and 3. 9 is bigger, so swap. The largest value is now at the end.',
  'Start a new pass. Compare 2 and 5. They are in order.',
  'Compare 5 and 1. 5 is bigger, so swap them.',
  'Compare 5 and 8. They are in order.',
  'Compare 8 and 3. 8 is bigger, so swap. 8 is now in place.',
  'Compare 2 and 1. 2 is bigger, so swap them.',
  'Compare 2 and 5. They are in order.',
  'Compare 5 and 3. 5 is bigger, so swap. Nothing is out of order, so the list is sorted.',
];

Scene frame(Frame f) {
  final s = f.step;
  final a = states[s];
  final p = pairs[s];
  final settled = s < 4 ? 0 : s < 8 ? 1 : s < 11 ? 2 : 6;
  return Scene(
    caption: captions[s],
    parts: [
      Bars([
        for (var i = 0; i < a.length; i++)
          Bar(
            'v${a[i]}',
            a[i],
            label: '${a[i]}',
            tone: (i == p || i == p + 1)
                ? 'accent'
                : (i >= 6 - settled ? 'good' : 'main'),
          ),
      ], max: 9),
    ],
    values: [Value('Swaps so far', swaps[s])],
  );
}