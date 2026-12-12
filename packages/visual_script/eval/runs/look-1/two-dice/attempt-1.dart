import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Ways to roll each sum with two dice',
  steps: [
    'Sum 2', 'Sum 3', 'Sum 4', 'Sum 5', 'Sum 6', 'Sum 7',
    'Sum 8', 'Sum 9', 'Sum 10', 'Sum 11', 'Sum 12',
  ],
  look: 'studio',
);

const counts = [1, 2, 3, 4, 5, 6, 5, 4, 3, 2, 1];

const captions = [
  'Sum 2 has one way: (1, 1).',
  'Sum 3 has two ways: (1, 2) and (2, 1).',
  'Sum 4 has three ways: (1, 3), (2, 2) and (3, 1).',
  'Sum 5 has four ways: (1, 4), (2, 3), (3, 2) and (4, 1).',
  'Sum 6 has five ways: (1, 5) through (5, 1).',
  'Sum 7 has six ways, more than any other sum.',
  'Sum 8 has five ways, one fewer than 7.',
  'Sum 9 has four ways.',
  'Sum 10 has three ways.',
  'Sum 11 has two ways: (5, 6) and (6, 5).',
  'Sum 12 has one way: (6, 6). All the counts add to 36 outcomes.',
];

Scene frame(Frame f) {
  final s = f.step;
  final soFar = counts.sublist(0, s + 1).fold<int>(0, (a, b) => a + b);
  return Scene(
    caption: captions[s],
    parts: [
      Bars(
        [
          for (var i = 0; i < 11; i++)
            Bar(
              's${i + 2}',
              i <= s ? counts[i] : 0,
              label: '${i + 2}',
              tone: i == s ? 'accent' : (i < s ? 'main' : 'muted'),
            ),
        ],
        max: 6,
        title: 'Ways to roll each sum',
      ),
    ],
    values: [
      Value('Ways for ${s + 2}', counts[s]),
      Value('Ways so far', soFar),
      Value('Total outcomes', 36),
    ],
  );
}