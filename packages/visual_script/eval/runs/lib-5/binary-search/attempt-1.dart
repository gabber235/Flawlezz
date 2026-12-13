import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Binary search for 37',
  steps: ['Check the middle', 'Go right', 'Check the middle again', 'Found 37'],
  look: 'studio',
);

Scene frame(Frame f) {
  const nums = [4, 9, 13, 18, 21, 25, 29, 33, 37, 41, 46, 52, 58, 64, 70];
  final lo = [0, 8, 8, 8][f.step];
  final hi = [14, 14, 10, 8][f.step];
  final mid = [7, 11, 9, 8][f.step];
  final ranges = ['1 to 15', '9 to 15', '9 to 11', '9'];
  final captions = [
    'The list is sorted. Binary search checks the middle number first: 33.',
    '33 is smaller than 37, so 37 cannot be on the left. Throw away the left half.',
    'The middle of what is left is 41. 37 is smaller, so the right half goes.',
    'The middle is 37. That is the number we were looking for, found in three checks.',
  ];
  return Scene(
    caption: captions[f.step],
    parts: [
      Bars(
        [
          for (var i = 0; i < nums.length; i++)
            Bar('n$i', nums[i],
                label: '${nums[i]}',
                tone: i == mid
                    ? (f.step == 3 ? 'good' : 'accent')
                    : (i < lo || i > hi ? 'muted' : 'main')),
        ],
        max: 70,
        title: 'Sorted list of 15 numbers',
      ),
    ],
    values: [
      Value('Range', ranges[f.step]),
      Value('Checks', [1, 2, 3, 3][f.step]),
    ],
  );
}