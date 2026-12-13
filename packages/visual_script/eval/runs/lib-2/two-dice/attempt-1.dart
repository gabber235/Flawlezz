import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Two dice: ways to make each sum',
  steps: [for (var s = 2; s <= 12; s++) 'Sum $s'],
  look: 'studio',
);

Scene frame(Frame f) {
  final k = f.step;
  final sum = k + 2;
  final counts = [for (var s = 2; s <= 12; s++) 6 - (s - 7).abs()];
  final ways = [
    for (var a = 1; a <= 6; a++)
      if (sum - a >= 1 && sum - a <= 6) '$a+${sum - a}',
  ];
  var total = 0;
  for (var i = 0; i <= k; i++) {
    total += counts[i];
  }
  final bars = [
    for (var i = 0; i <= k; i++)
      Bar('s${i + 2}', counts[i],
          label: '${i + 2}', tone: i == k ? 'accent' : 'main'),
  ];
  final things = <Thing>[
    for (var i = 0; i < ways.length; i++) Node('w$i', ways[i], tone: 'accent'),
  ];
  final noun = ways.length == 1 ? 'way' : 'ways';
  final note = sum == 7 ? ' Seven has the most.' : '';

  return Scene(
    caption: '${ways.length} $noun to roll $sum: ${ways.join(', ')}.$note',
    parts: [
      Diagram(things: things, layout: 'row'),
      Bars(bars, max: 6, title: 'Ways per sum'),
    ],
    values: [
      Value('Ways', ways.length),
      Value('Running total', total),
      Value('Chance', '${ways.length}/36'),
    ],
  );
}