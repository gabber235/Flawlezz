import 'package:visual/visual.dart';

const counts = [1, 2, 3, 4, 5, 6, 5, 4, 3, 2, 1];

Visual visual() => Visual(
  title: 'Sums of two dice',
  steps: ['Two dice', for (var s = 2; s <= 12; s++) 'Sum $s'],
  look: 'studio',
);

Scene frame(Frame f) {
  final sum = f.step + 1;
  final shown = [for (var i = 0; i < 11; i++) i < f.step ? counts[i] : 0];
  final total = shown.fold(0, (a, b) => a + b);

  final pairs = <List<int>>[];
  if (sum >= 2) {
    for (var a = 1; a <= 6; a++) {
      final b = sum - a;
      if (b >= 1 && b <= 6) pairs.add([a, b]);
    }
  }

  final caption = f.step == 0
      ? 'Two dice make 36 equally likely ordered pairs. We count the pairs for each sum.'
      : f.step == 6
          ? 'Sum 7 has 6 ways, the most of any sum, so it is the most likely.'
          : 'Sum $sum can be made in ${counts[f.step - 1]} ways.';

  return Scene(
    caption: caption,
    parts: [
      Bars(
        [
          for (var i = 0; i < 11; i++)
            Bar(
              's${i + 2}',
              shown[i],
              label: '${i + 2}',
              tone: i == f.step - 1 ? 'accent' : (i < f.step ? 'main' : 'muted'),
            ),
        ],
        max: 6,
        title: 'Ways to roll each sum',
      ),
      Diagram(
        things: pairs.isEmpty
            ? [Node('none', '6 x 6 = 36 pairs', tone: 'muted')]
            : [
                for (var i = 0; i < pairs.length; i++)
                  Node('p$i', '${pairs[i][0]} + ${pairs[i][1]}', tone: 'accent'),
              ],
        layout: 'row',
      ),
    ],
    values: [
      Value('Sum', f.step == 0 ? '-' : '$sum'),
      Value('Ways', pairs.length),
      Value('Counted', total),
    ],
  );
}