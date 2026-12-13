import 'package:visual/visual.dart';

const sorted = [2, 5, 8, 12, 16, 19, 23, 27, 31, 37, 41, 44, 48, 52, 60];
const target = 37;
const ranges = [[0, 14], [8, 14], [8, 10]];
const mids = [7, 11, 9];

Visual visual() => Visual(
  title: 'Binary search for 37',
  steps: ['Check the middle: 27', 'Check the middle: 44', 'Found 37'],
  look: 'studio',
);

String toneOf(int i, int lo, int hi, int mid, bool found) {
  if (i == mid) return found ? 'good' : 'accent';
  if (i < lo || i > hi) return 'muted';
  return 'main';
}

Scene frame(Frame f) {
  final lo = ranges[f.step][0];
  final hi = ranges[f.step][1];
  final mid = mids[f.step];
  final found = f.step == 2;
  final captions = [
    'Check the middle, 27. It is less than 37, so the left half is thrown away.',
    'Check the middle, 44. It is more than 37, so the right half is thrown away.',
    'The middle is 37. The search is over.',
  ];
  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(things: [
        for (var i = 0; i < sorted.length; i++)
          Node(
            'n$i',
            '${sorted[i]}',
            sub: 'i=$i',
            shape: 'round',
            at: P(i.toDouble(), 0),
            tone: toneOf(i, lo, hi, mid, found),
          ),
      ]),
    ],
    values: [
      Value('Looking for', target),
      Value('Checks so far', f.step + 1),
      Value('Range', '$lo to $hi'),
    ],
  );
}