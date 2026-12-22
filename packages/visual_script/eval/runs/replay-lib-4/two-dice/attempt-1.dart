import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Two dice: ways to make each sum',
  steps: ['Sum 2', 'Sum 3', 'Sum 4', 'Sum 5', 'Sum 6', 'Sum 7', 'All sums'],
  look: 'studio',
);

const List<int> ways = [1, 2, 3, 4, 5, 6, 5, 4, 3, 2, 1]; // sums 2 to 12

Scene frame(Frame f) {
  final allShown = f.step == 6;
  final shown = allShown ? 11 : f.step + 1;

  final bars = <Bar>[];
  for (var i = 0; i < shown; i++) {
    final isNow = allShown ? ways[i] == 6 : i == f.step;
    bars.add(Bar(
      's${i + 2}',
      ways[i],
      label: '${i + 2}',
      tone: isNow ? 'accent' : (allShown && ways[i] == 6 ? 'good' : 'main'),
    ));
  }

  var counted = 0;
  for (var i = 0; i < shown; i++) {
    counted += ways[i];
  }

  final captions = [
    'Sum 2 needs both dice to show 1: one way.',
    'Sum 3 is (1,2) or (2,1): two ways.',
    'Sum 4 is (1,3), (2,2) or (3,1): three ways.',
    'Sum 5 has four ways, from (1,4) to (4,1).',
    'Sum 6 has five ways, from (1,5) to (5,1).',
    'Sum 7 has six ways, the most of any sum.',
    'The counts rise to 7 and fall again. Seven is most likely: 6 of 36 outcomes.',
  ];

  return Scene(
    caption: captions[f.step],
    parts: [
      Bars(bars, max: 6, unit: '', title: 'Ways to roll each sum'),
    ],
    values: allShown
        ? [Value('Ways for 7', 6), Value('Chance', '6 in 36')]
        : [Value('Ways now', ways[f.step]), Value('Outcomes counted', counted)],
  );
}