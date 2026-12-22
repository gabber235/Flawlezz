import 'package:visual/visual.dart';

const pairs = [
  [0, 1], [1, 2], [2, 3], [3, 4], [4, 5], // pass 1
  [0, 1], [1, 2], [2, 3], [3, 4],         // pass 2
  [0, 1], [1, 2], [2, 3],                 // pass 3
];

({List<int> array, int swaps}) run(int n) {
  final a = [5, 2, 8, 1, 9, 3];
  var swaps = 0;
  for (var k = 0; k < n; k++) {
    final i = pairs[k][0], j = pairs[k][1];
    if (a[i] > a[j]) {
      final t = a[i];
      a[i] = a[j];
      a[j] = t;
      swaps++;
    }
  }
  return (array: a, swaps: swaps);
}

Visual visual() => Visual(
  title: 'Bubble sort',
  steps: [
    'Pass 1: 5 vs 2',
    'Pass 1: 5 vs 8',
    'Pass 1: 8 vs 1',
    'Pass 1: 8 vs 9',
    'Pass 1: 9 vs 3',
    'Pass 2: 2 vs 5',
    'Pass 2: 5 vs 1',
    'Pass 2: 5 vs 8',
    'Pass 2: 8 vs 3',
    'Pass 3: 2 vs 1',
    'Pass 3: 2 vs 5',
    'Pass 3: 5 vs 3',
  ],
  look: 'studio',
);

Scene frame(Frame f) {
  final before = run(f.step).array;
  final after = run(f.step + 1);
  final i = pairs[f.step][0], j = pairs[f.step][1];
  final a = before[i], b = before[j];
  final swapped = a > b;
  final verdict = swapped
      ? '$a is larger than $b, so they swap.'
      : '$a is not larger than $b, so nothing changes.';
  final sorted = f.step == 11;

  return Scene(
    caption: sorted ? '$verdict The list is sorted.' : verdict,
    parts: [
      Diagram(
        things: [
          for (var k = 0; k < 6; k++)
            Node(
              'v${after.array[k]}',
              '${after.array[k]}',
              at: P(k * 1.2, 0),
              tone: sorted
                  ? 'good'
                  : (k == i || k == j ? 'accent' : 'main'),
            ),
        ],
      ),
    ],
    values: [
      Value('Comparisons', f.step + 1),
      Value('Swaps', after.swaps),
    ],
  );
}