import 'package:visual/visual.dart';

const data = [3, 8, 12, 17, 21, 26, 29, 33, 35, 37, 42, 46, 50, 58, 63];

Visual visual() => Visual(
  title: 'Binary search for 37',
  steps: ['Check the middle', 'Keep the right half', 'Found 37'],
  look: 'studio',
);

Scene frame(Frame f) {
  final lo = [0, 8, 8][f.step];
  final hi = [14, 14, 10][f.step];
  final mid = (lo + hi) ~/ 2;
  final found = f.step == 2;

  String toneFor(int i) {
    if (i == mid) return found ? 'good' : 'accent';
    if (i < lo || i > hi) return 'muted';
    return 'main';
  }

  final cells = <Thing>[
    for (var i = 0; i < data.length; i++)
      Node('c$i', '${data[i]}',
          sub: 'index $i', at: P(i.toDouble(), 0), tone: toneFor(i)),
    Node('target', 'Looking for 37', at: P(7, -1.5), tone: 'other'),
  ];

  final captions = [
    'The middle value is 33. 37 is bigger, so 33 and everything left of it cannot be the answer.',
    'The middle of the remaining range is 46. 37 is smaller, so 46 and everything right of it are discarded.',
    'The middle of the last range is 37, the target. The search stops here.',
  ];

  return Scene(
    caption: captions[f.step],
    parts: [Diagram(things: cells)],
    values: [
      Value('Middle', data[mid]),
      Value('Range', '$lo to $hi'),
      Value('Checks', f.step + 1),
    ],
  );
}