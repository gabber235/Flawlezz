import 'package:visual/visual.dart';

const int sides = 6;

List<List<int>> pairsFor(int s) => [
  for (var a = 1; a <= sides; a++)
    if (s - a >= 1 && s - a <= sides) [a, s - a],
];

Visual visual() => Visual(
  title: 'Two dice: ways to make each sum',
  steps: <String>[for (var s = 2; s <= 12; s++) 'Sum $s'],
  look: 'studio',
);

Scene frame(Frame f) {
  final cur = 2 + f.step;
  final here = pairsFor(cur);
  final ways = here.length;

  var total = 0;
  for (var s = 2; s <= cur; s++) {
    total += pairsFor(s).length;
  }

  final cells = <Node>[
    for (var a = 1; a <= sides; a++)
      for (var b = 1; b <= sides; b++)
        Node(
          'c$a$b',
          '$a+$b',
          at: P(a - 1.0, b - 1.0),
          tone: a + b == cur
              ? 'accent'
              : (a + b < cur ? 'good' : 'muted'),
        ),
  ];

  final bars = <Bar>[
    for (var s = 2; s <= 12; s++)
      Bar('s$s', s <= cur ? pairsFor(s).length : 0, label: '$s'),
  ];

  final list = here.map((p) => '${p[0]}+${p[1]}').join(', ');

  return Scene(
    caption: 'Sum $cur: $list, so $ways ${ways == 1 ? 'way' : 'ways'}.',
    parts: [
      Diagram(
        things: [...cells],
        links: <Link>[],
        tokens: <Token>[],
      ),
      Bars(bars, max: 6, title: 'Ways per sum'),
    ],
    values: [
      Value('Sum', cur),
      Value('Ways', ways),
      Value('Total so far', total),
    ],
  );
}