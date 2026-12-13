import 'package:visual/visual.dart';

const vals = [1, 4, 8, 11, 15, 19, 24, 29, 33, 37, 41, 46, 50, 58, 66];

Visual visual() => Visual(
  title: 'Binary search for 37',
  steps: ['Check 29', 'Check 46', 'Found 37'],
  look: 'studio',
);

Scene frame(Frame f) {
  final step = f.step;
  final mid = [7, 11, 9][step];
  final lo = [0, 8, 8][step];
  final hi = [14, 14, 10][step];
  final caption = [
    'The middle value is 29. Since 37 is bigger, the left half is thrown away.',
    'The middle of the remaining numbers is 46. Since 37 is smaller, the right half is thrown away.',
    'Only 33, 37 and 41 remain. The middle is 37, so it is found after 3 checks.',
  ][step];

  return Scene(
    caption: caption,
    parts: [
      Diagram(
        things: <Thing>[
          Subject('shelf', 'sorted-bookshelf', at: P(7, 0), size: 3,
              params: [Param('sorted', 1)],
              spots: [Spot('book6', label: 'Middle')]),
          for (var i = 0; i < 15; i++)
            Node(
              'n$i',
              '${vals[i]}',
              at: P(i.toDouble(), 3),
              shape: 'box',
              tone: step == 2 && i == mid
                  ? 'good'
                  : i == mid
                      ? 'accent'
                      : (i < lo || i > hi)
                          ? 'muted'
                          : 'main',
            ),
        ],
      ),
    ],
    values: [
      Value('Checks', step + 1),
      Value('Middle', vals[mid]),
    ],
  );
}