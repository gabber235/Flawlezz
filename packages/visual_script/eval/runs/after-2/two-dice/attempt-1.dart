import 'package:visual/visual.dart';

const sums = [2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12];

// Number of ordered pairs (a, b), with a and b each from 1 to 6, that add to s.
int ways(int s) {
  var n = 0;
  for (var a = 1; a <= 6; a++) {
    final b = s - a;
    if (b >= 1 && b <= 6) n++;
  }
  return n;
}

String pairsText(int s) {
  final out = <String>[];
  for (var a = 1; a <= 6; a++) {
    final b = s - a;
    if (b >= 1 && b <= 6) out.add('($a,$b)');
  }
  return out.join(' ');
}

Visual visual() => Visual(
  title: 'Ways to roll each sum with two dice',
  steps: [for (final s in sums) 'Sum $s'],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = sums[f.step];
  final n = ways(s);

  // Running total of outcomes counted so far.
  var total = 0;
  for (var i = 0; i <= f.step; i++) {
    total += ways(sums[i]);
  }

  // Sums not yet reached stay at zero, so the bars build up from left to right.
  final counts = [for (final t in sums) t <= s ? ways(t) : 0];

  final extra = f.step == sums.length - 1
      ? ' Seven has the most: 6 of 36 outcomes.'
      : '';

  return Scene(
    caption: 'Sum $s: ${pairsText(s)} gives $n ${n == 1 ? 'way' : 'ways'}.$extra',
    parts: [
      Bars(
        [
          for (var i = 0; i < sums.length; i++)
            Bar('s${sums[i]}', counts[i], label: '${sums[i]}'),
        ],
        max: 6,
        unit: '',
        title: 'Ways to roll each sum',
      ),
    ],
    values: [
      Value('Sum', s),
      Value('Ways for this sum', n),
      Value('Outcomes counted', total),
    ],
  );
}