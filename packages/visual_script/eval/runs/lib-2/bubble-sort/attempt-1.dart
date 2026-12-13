import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Bubble sort',
  steps: ['Start', 'Swap 5 and 2', 'Swap 8 and 1', 'Swap 9 and 3', 'Swap 5 and 1', 'Swap 8 and 3', 'Swap 2 and 1', 'Swap 5 and 3', 'Sorted'],
  look: 'studio',
);

Scene frame(Frame f) {
  final orders = <List<int>>[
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
  final pairs = <List<int>>[[], [0, 1], [2, 3], [4, 5], [1, 2], [3, 4], [0, 1], [2, 3], []];
  final settled = <List<int>>[[], [], [], [5], [5], [4, 5], [4, 5], [3, 4, 5], [0, 1, 2, 3, 4, 5]];
  final passes = [1, 1, 1, 1, 2, 2, 3, 3, 4];
  final swaps = [0, 1, 2, 3, 4, 5, 6, 7, 7];
  final captions = [
    'Bubble sort walks along the list, comparing neighbours and swapping them when they are out of order.',
    'Five is bigger than two, so they swap. Five and eight are in order, so they stay.',
    'Eight is bigger than one, so they swap. Eight and nine are in order.',
    'Nine is bigger than three, so they swap. Nine has reached the end of the list.',
    'Second pass. Five is bigger than one, so they swap. Two and five were already in order.',
    'Eight is bigger than three, so they swap. Eight is now in its final place.',
    'Third pass. Two is bigger than one, so they swap.',
    'Five is bigger than three, so they swap. Five is now in its final place.',
    'A pass with no swaps means every neighbour pair is in order: the list is sorted.',
  ];
  final a = orders[f.step];
  return Scene(
    caption: captions[f.step],
    parts: [
      Bars([
        for (var i = 0; i < a.length; i++)
          Bar(
            'n${a[i]}',
            a[i],
            label: '${a[i]}',
            tone: pairs[f.step].contains(i)
                ? 'accent'
                : settled[f.step].contains(i)
                    ? 'good'
                    : 'main',
          ),
      ], max: 10),
    ],
    values: [
      Value('Pass', passes[f.step]),
      Value('Swaps', swaps[f.step]),
    ],
  );
}