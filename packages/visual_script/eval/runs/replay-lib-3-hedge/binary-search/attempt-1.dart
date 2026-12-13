import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Binary search for 37',
  steps: ['Start', 'Check 27', 'Check 44', 'Found 37'],
  look: 'studio',
);

const values = [2, 5, 8, 12, 16, 19, 23, 27, 31, 37, 41, 44, 48, 52, 60];
const lows = [0, 0, 8, 8];
const highs = [14, 14, 14, 10];
const mids = [-1, 7, 11, 9];
const captions = [
  'The list is sorted, so each check can throw away half of what is left. We search all 15 numbers.',
  'The middle number is 27. It is less than 37, so 37 must be to the right. The left half is discarded.',
  'The middle of the remaining numbers is 44. It is greater than 37, so the right half is discarded.',
  'The middle number is 37. The search stops after 3 checks.',
];

String toneOf(int i, int s, int lo, int hi, int mid) {
  if (i == mid) return s == 3 ? 'good' : 'accent';
  if (i < lo || i > hi) return 'muted';
  return 'main';
}

Scene frame(Frame f) {
  final s = f.step;
  final lo = lows[s];
  final hi = highs[s];
  final mid = mids[s];
  return Scene(
    caption: captions[s],
    parts: [
      Bars(
        <Bar>[
          for (var i = 0; i < values.length; i++)
            Bar(
              'n$i',
              values[i],
              label: '${values[i]}',
              tone: toneOf(i, s, lo, hi, mid),
            ),
        ],
        max: 60,
      ),
    ],
    values: [
      Value('Range', '$lo to $hi'),
      Value('Middle', mid >= 0 ? '${values[mid]}' : '-'),
      Value('Checks', s),
    ],
  );
}