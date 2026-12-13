import 'package:visual/visual.dart';

const nums = [4, 8, 11, 15, 19, 22, 26, 29, 33, 37, 41, 45, 50, 56, 63];

Visual visual() => Visual(
  title: 'Binary search for 37',
  steps: ['Check middle', 'Drop left half', 'Found 37'],
  look: 'studio',
);

Scene frame(Frame f) {
  final lo = [0, 8, 8][f.step];
  final hi = [14, 14, 10][f.step];
  final mid = [7, 11, 9][f.step];
  return Scene(
    caption: [
      'The middle value is 29. It is less than 37, so 37 can only be in the right half.',
      'The middle value is 45. It is more than 37, so 37 can only be in the left part.',
      'The middle value is 37. The search stops after 3 checks.',
    ][f.step],
    parts: [
      Bars([
        for (var i = 0; i < nums.length; i++)
          Bar(
            'n$i',
            nums[i],
            label: '${nums[i]}',
            tone: i == mid
                ? (f.step == 2 ? 'good' : 'accent')
                : (i < lo || i > hi ? 'muted' : 'main'),
          ),
      ], max: 70, title: 'Sorted list of 15 numbers'),
    ],
    values: [
      Value('Checks', f.step + 1),
      Value('Range', '$lo to $hi'),
      Value('Middle', nums[mid]),
    ],
  );
}