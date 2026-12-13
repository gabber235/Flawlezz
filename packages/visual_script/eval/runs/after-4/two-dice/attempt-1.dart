import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Two dice: ways to make each sum',
  steps: [for (var s = 2; s <= 12; s++) 'Sum $s'],
  look: 'studio',
);

int ways(int s) {
  var n = 0;
  for (var a = 1; a <= 6; a++) {
    for (var b = 1; b <= 6; b++) {
      if (a + b == s) n++;
    }
  }
  return n;
}

Scene frame(Frame f) {
  final target = f.step + 2;
  final w = ways(target);
  final total = [for (var s = 2; s <= target; s++) ways(s)]
      .fold(0, (x, y) => x + y);

  final cells = <Thing>[];
  for (var a = 1; a <= 6; a++) {
    for (var b = 1; b <= 6; b++) {
      final s = a + b;
      final tone = s == target
          ? 'accent'
          : (s < target ? 'good' : 'muted');
      cells.add(Node('o$a$b', '$s', at: P(b * 1.0, a * 1.0), tone: tone));
    }
  }

  final pairs = [
    for (var a = 1; a <= 6; a++)
      for (var b = 1; b <= 6; b++)
        if (a + b == target) '($a,$b)',
  ].join(' ');

  return Scene(
    caption: 'Sum $target: $w ways, $pairs. Rolls counted so far: $total of 36.',
    parts: [
      Diagram(things: cells),
      Bars(
        [
          for (var s = 2; s <= 12; s++)
            Bar('s$s', s <= target ? ways(s) : 0, label: '$s'),
        ],
        max: 6,
        title: 'Ways per sum',
      ),
    ],
    values: [
      Value('Ways for this sum', w),
      Value('Rolls counted', total),
    ],
  );
}