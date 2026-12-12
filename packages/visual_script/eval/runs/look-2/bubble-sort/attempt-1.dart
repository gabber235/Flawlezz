import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Bubble sort',
  steps: [
    'Pass 1: 5 and 2',
    'Pass 1: 5 and 8',
    'Pass 1: 8 and 1',
    'Pass 1: 8 and 9',
    'Pass 1: 9 and 3',
    'Pass 2: 2 and 5',
    'Pass 2: 5 and 1',
    'Pass 2: 5 and 8',
    'Pass 2: 8 and 3',
    'Pass 3: 2 and 1',
    'Pass 3: 2 and 5',
    'Pass 3: 5 and 3',
  ],
  look: 'studio',
);

const after = [
  [2, 5, 8, 1, 9, 3], [2, 5, 8, 1, 9, 3], [2, 5, 1, 8, 9, 3], [2, 5, 1, 8, 9, 3],
  [2, 5, 1, 8, 3, 9], [2, 5, 1, 8, 3, 9], [2, 1, 5, 8, 3, 9], [2, 1, 5, 8, 3, 9],
  [2, 1, 5, 3, 8, 9], [1, 2, 5, 3, 8, 9], [1, 2, 5, 3, 8, 9], [1, 2, 3, 5, 8, 9],
];
const left = [0, 1, 2, 3, 4, 0, 1, 2, 3, 0, 1, 2]; // index of the left value compared
const swapped = [true, false, true, false, true, false, true, false, true, true, false, true];
const swapCount = [1, 1, 2, 2, 3, 3, 4, 4, 5, 6, 6, 7];
const settled = [1, 1, 1, 1, 1, 2, 2, 2, 2, 2, 2, 6]; // count of final values at the end
const captions = [
  'Compare 5 and 2. Out of order, so swap.', 'Compare 5 and 8. In order, so leave them.',
  'Compare 8 and 1. Out of order, so swap.', 'Compare 8 and 9. In order, so leave them.',
  'Compare 9 and 3. Out of order, so swap. 9 is in its final place.', 'Compare 2 and 5. In order, so leave them.',
  'Compare 5 and 1. Out of order, so swap.', 'Compare 5 and 8. In order, so leave them.',
  'Compare 8 and 3. Out of order, so swap. 8 and 9 are in place.', 'Compare 2 and 1. Out of order, so swap.',
  'Compare 2 and 5. In order, so leave them.', 'Compare 5 and 3. Out of order, so swap. The list is sorted.',
];

Scene frame(Frame f) {
  final s = f.step;
  final v = after[s];
  String toneAt(int i) {
    if (i >= v.length - settled[s]) return 'good';
    return i == left[s] || i == left[s] + 1 ? 'accent' : 'main';
  }
  return Scene(
    caption: captions[s],
    parts: [
      Bars([for (var i = 0; i < v.length; i++) Bar('n${v[i]}', v[i], label: '${v[i]}', tone: toneAt(i))], max: 10),
    ],
    values: [Value('Swaps so far', swapCount[s]), Value('This compare', swapped[s] ? 'swapped' : 'no swap')],
  );
}