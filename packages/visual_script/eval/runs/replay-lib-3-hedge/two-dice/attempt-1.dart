import 'package:visual/visual.dart';

const ways = [1, 2, 3, 4, 5, 6, 5, 4, 3, 2, 1];

Visual visual() => Visual(
  title: 'Sums of two dice',
  steps: ['Sum 2', 'Sums 3 and 4', 'Sums 5 and 6', 'Sum 7', 'Sums 8 to 12', 'Compare'],
  look: 'studio',
);

Scene frame(Frame f) {
  final shown = [2, 4, 6, 7, 12, 12][f.step];
  final lo = [2, 3, 5, 7, 8, 2][f.step];
  final hi = shown;
  var total = 0;
  for (var s = 2; s <= shown; s++) {
    total += ways[s - 2];
  }

  return Scene(
    caption: [
      'A sum of 2 needs both dice to show 1: one way.',
      'A sum of 3 has 2 ways (1+2, 2+1). A sum of 4 has 3 ways.',
      'A sum of 5 has 4 ways and a sum of 6 has 5 ways.',
      'A sum of 7 has 6 ways: 1+6, 2+5, 3+4, 4+3, 5+2, 6+1.',
      'Sums 8 to 12 have 5, 4, 3, 2, 1 ways: fewer, because high totals need high rolls.',
      'Seven has 6 of the 36 outcomes, more than any other sum.',
    ][f.step],
    parts: [
      Bars(
        <Bar>[
          for (var s = 2; s <= 12; s++)
            Bar(
              's$s',
              s <= shown ? ways[s - 2] : 0,
              label: '$s',
              tone: f.step == 5 && s == 7
                  ? 'good'
                  : (s >= lo && s <= hi ? 'accent' : (s <= shown ? 'main' : 'muted')),
            ),
        ],
        max: 6,
        unit: 'ways',
        title: 'Ways to roll each sum',
      ),
    ],
    values: [
      Value('Outcomes counted', total),
      Value('Total outcomes', '36'),
    ],
  );
}