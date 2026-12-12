import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Two dice: why 7 is most likely',
  steps: [
    'Sum 2', 'Sum 3', 'Sum 4', 'Sum 5', 'Sum 6', 'Sum 7',
    'Sum 8', 'Sum 9', 'Sum 10', 'Sum 11', 'Sum 12', 'Compare',
  ],
  inputs: [],
);

int waysFor(int s) {
  var n = 0;
  for (var a = 1; a <= 6; a++) {
    for (var b = 1; b <= 6; b++) {
      if (a + b == s) n++;
    }
  }
  return n;
}

Scene frame(Frame f) {
  final step = f.step;
  final last = step == 11;
  final current = last ? 7 : 2 + step;
  final shownUpTo = last ? 12 : 2 + step;
  final ways = waysFor(current);

  final shapes = <Shape>[];

  // 6 x 6 grid of outcomes of the two dice.
  const x0 = 8.0;
  const y0 = 12.0;
  for (var a = 1; a <= 6; a++) {
    for (var b = 1; b <= 6; b++) {
      final hit = a + b == current;
      shapes.add(Rect(
        'c${a}x$b',
        P(x0 + (a - 1) * 9, y0 + (b - 1) * 9),
        8,
        8,
        tone: hit ? 'accent' : 'muted',
        fill: hit,
      ));
    }
  }
  shapes.add(Label('gridlbl', P(35, 74), 'All 36 outcomes'));

  // Bar chart of ways per sum, built up to the current sum.
  const baseY = 84.0;
  shapes.add(Seg('base', P(78, baseY), P(156, baseY), tone: 'muted'));
  for (var s = 2; s <= shownUpTo; s++) {
    final i = s - 2;
    final w = waysFor(s);
    final h = w * 5.0;
    final x = 80.0 + i * 7;
    final isCurrent = s == current;
    shapes.add(Rect(
      'bar$s',
      P(x, baseY - h),
      5,
      h,
      tone: isCurrent ? 'accent' : 'main',
    ));
    shapes.add(Label('cnt$s', P(x + 2.5, baseY - h - 5), '$w'));
    shapes.add(Label('sum$s', P(x + 2.5, 92), '$s'));
  }

  final caption = last
      ? 'Sum 7 has 6 ways, more than any other sum. The bar chart peaks there.'
      : 'Sum $current: $ways of the 36 outcomes add to $current. They are highlighted in the grid.';

  return Scene(
    caption: caption,
    parts: [Sketch(shapes)],
    values: [
      Value('Sum', current),
      Value('Ways', ways),
      Value('Outcomes', 36),
    ],
  );
}