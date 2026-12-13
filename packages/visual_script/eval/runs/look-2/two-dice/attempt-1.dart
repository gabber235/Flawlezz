import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Two dice: ways to make each sum',
  steps: [for (var s = 2; s <= 12; s++) 'Sum $s'],
  look: 'studio',
);

Scene frame(Frame f) {
  final sum = f.step + 2;
  final pairs = <(int, int)>[];
  for (var a = 1; a <= 6; a++) {
    final b = sum - a;
    if (b >= 1 && b <= 6) pairs.add((a, b));
  }
  final ways = pairs.length;
  var total = 0;
  for (var s = 2; s <= sum; s++) {
    total += 6 - (s - 7).abs();
  }
  final list = pairs.map((p) => '${p.$1}+${p.$2}').join(', ');
  final tail = sum == 7
      ? ' Seven has the most pairs, so it is the most likely sum.'
      : '';
  return Scene(
    caption: 'Sum $sum can be made $ways ${ways == 1 ? 'way' : 'ways'}: $list.$tail',
    parts: [
      Diagram(
        layout: 'row',
        things: [
          for (final p in pairs)
            Node('p${p.$1}${p.$2}', '${p.$1} + ${p.$2}', tone: 'accent'),
        ],
      ),
      Bars(
        [
          for (var s = 2; s <= 12; s++)
            Bar(
              's$s',
              s <= sum ? 6 - (s - 7).abs() : 0,
              label: '$s',
              tone: s == sum ? 'accent' : s < sum ? 'good' : 'muted',
            ),
        ],
        max: 6,
        title: 'Ways per sum',
      ),
    ],
    values: [
      Value('Ways', ways),
      Value('Total so far', total),
      Value('Outcomes', 36),
    ],
  );
}