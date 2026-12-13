import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Sum of two dice',
  steps: [
    'Sum 2', 'Sum 3', 'Sum 4', 'Sum 5', 'Sum 6', 'Sum 7',
    'Sum 8', 'Sum 9', 'Sum 10', 'Sum 11', 'Sum 12', 'Compare',
  ],
  look: 'studio',
);

const sums = [2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12];
const ways = [1, 2, 3, 4, 5, 6, 5, 4, 3, 2, 1];
const pairs = [
  '(1,1)',
  '(1,2), (2,1)',
  '(1,3), (2,2), (3,1)',
  '(1,4), (2,3), (3,2), (4,1)',
  '(1,5), (2,4), (3,3), (4,2), (5,1)',
  '(1,6), (2,5), (3,4), (4,3), (5,2), (6,1)',
  '(2,6), (3,5), (4,4), (5,3), (6,2)',
  '(3,6), (4,5), (5,4), (6,3)',
  '(4,6), (5,5), (6,4)',
  '(5,6), (6,5)',
  '(6,6)',
];

Scene frame(Frame f) {
  final done = f.step == 11;
  final current = done ? 5 : f.step;
  final bars = [
    for (var i = 0; i < 11; i++)
      Bar(
        's$i',
        i <= current ? ways[i] : 0,
        label: '${sums[i]}',
        tone: done
            ? (sums[i] == 7 ? 'good' : 'main')
            : i == f.step
                ? 'accent'
                : i < f.step
                    ? 'main'
                    : 'muted',
      ),
  ];
  final caption = done
      ? 'Seven has the most ways, 6 of the 36 outcomes, so it is the most likely sum.'
      : 'Sum ${sums[f.step]} has ${ways[f.step]} way${ways[f.step] == 1 ? '' : 's'}: ${pairs[f.step]}.';
  return Scene(
    caption: caption,
    parts: [Bars(bars, max: 6, unit: '', title: 'Ways to roll each sum')],
    values: [
      Value('Ways for this sum', ways[current]),
      Value('Total outcomes', 36),
    ],
  );
}