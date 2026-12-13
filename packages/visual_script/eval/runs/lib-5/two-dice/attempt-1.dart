import 'package:visual/visual.dart';

const ways = [1, 2, 3, 4, 5, 6, 5, 4, 3, 2, 1];
const shown = [3, 6, 9, 11];
const captions = [
  'Sums 2, 3 and 4 can be made in 1, 2 and 3 ways out of 36 outcomes.',
  'Sums 5, 6 and 7 add 4, 5 and 6 ways. Seven has the most so far.',
  'Sums 8, 9 and 10 fall back to 5, 4 and 3 ways.',
  'Sums 11 and 12 are the rarest. Seven, with 6 ways, is the most likely sum.',
];

Visual visual() => Visual(
      title: 'Two dice: ways to make each sum',
      steps: ['Sums 2 to 4', 'Sums 5 to 7', 'Sums 8 to 10', 'Sums 11 and 12'],
      look: 'studio',
    );

Scene frame(Frame f) {
  final n = shown[f.step];
  final last = n - 1;
  final bars = <Bar>[];
  for (var i = 0; i < 11; i++) {
    final sum = i + 2;
    final tone = i >= n
        ? 'muted'
        : (f.step == 3 && sum == 7)
            ? 'good'
            : i == last
                ? 'accent'
                : 'main';
    bars.add(Bar('s$sum', i < n ? ways[i] : 0, label: '$sum', tone: tone));
  }
  return Scene(
    caption: captions[f.step],
    parts: [
      Bars(bars, max: 6, unit: 'ways', title: 'Ways to roll each sum'),
    ],
    values: [
      Value('Outcomes', 36),
      Value('Sums shown', n - 0 > 0 ? '${sumsShown(n)}' : '0'),
      Value('Most likely', f.step == 3 ? '7 (6 ways)' : 'still counting'),
    ],
  );
}

int sumsShown(int n) => n;