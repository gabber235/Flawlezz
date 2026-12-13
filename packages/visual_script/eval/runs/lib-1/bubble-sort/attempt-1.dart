import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Bubble sort',
  steps: ['Start', 'Swap 5 and 2', 'Swap 8 and 1', 'Swap 9 and 3', 'Swap 5 and 1', 'Swap 8 and 3', 'Swap 2 and 1', 'Swap 5 and 3', 'Sorted'],
  look: 'studio',
);

Scene frame(Frame f) {
  const states = <List<int>>[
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
  const pairs = <List<int>>[[], [5, 2], [8, 1], [9, 3], [5, 1], [8, 3], [2, 1], [5, 3], []];
  const settled = [0, 0, 0, 1, 1, 2, 2, 3, 6];
  const captions = [
    'Bubble sort compares neighbours and swaps them when they are out of order.',
    'Five is bigger than two, so they swap.',
    'Eight is bigger than one, so they swap.',
    'Nine is bigger than three, so they swap. Nine is now in its final place.',
    'Five is bigger than one, so they swap.',
    'Eight is bigger than three, so they swap. Eight is now in its final place.',
    'Two is bigger than one, so they swap.',
    'Five is bigger than three, so they swap. Five is now in its final place.',
    'No pair is out of order: the list is sorted.',
  ];
  final sorted = [1, 2, 3, 5, 8, 9];
  final done = sorted.sublist(6 - settled[f.step]);
  final values = states[f.step];
  final swapped = f.step > 7 ? 7 : f.step;
  return Scene(
    caption: captions[f.step],
    parts: [
      Bars([
        for (final v in values)
          Bar('n$v', v, label: '$v',
              tone: pairs[f.step].contains(v)
                  ? 'accent'
                  : done.contains(v)
                      ? 'good'
                      : 'main'),
      ], max: 10),
    ],
    values: [Value('Swaps', swapped)],
  );
}