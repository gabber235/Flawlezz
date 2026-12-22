import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Binary search for 37',
  steps: ['Check the middle: 33', 'Keep the right half: 52', 'Keep the left part: 41', 'Found 37'],
  look: 'studio',
);

Scene frame(Frame f) {
  const values = [4, 9, 12, 17, 21, 25, 29, 33, 37, 41, 46, 52, 58, 63, 70];
  const lo = [0, 8, 8, 8];
  const hi = [14, 14, 10, 8];
  const mid = [7, 11, 9, 8];
  final s = f.step;
  return Scene(
    caption: [
      'Binary search needs a sorted list. The middle value is 33, which is smaller than 37, so 37 must be to the right and the left half is thrown away.',
      'The middle of the remaining right half is 52, which is bigger than 37, so 37 must be to the left and the right half is thrown away.',
      'The middle of what is left is 41, which is bigger than 37, so the right part is thrown away. Only 37 remains.',
      '37 is the middle of the last part: found in four checks instead of up to fifteen.',
    ][s],
    parts: [
      Bars(
        [
          for (var i = 0; i < values.length; i++)
            Bar(
              'n${values[i]}',
              values[i],
              label: '${values[i]}',
              tone: s == 3 && i == 8
                  ? 'good'
                  : i == mid[s]
                      ? 'accent'
                      : (i < lo[s] || i > hi[s])
                          ? 'muted'
                          : 'main',
            ),
        ],
        max: 70,
        title: 'Sorted list of 15 numbers',
      ),
    ],
    values: [
      Value('Checked', [33, 52, 41, 37][s]),
      Value('Still in range', ['15', '7', '3', '1'][s]),
    ],
  );
}