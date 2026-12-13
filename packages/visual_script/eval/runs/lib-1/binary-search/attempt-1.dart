import 'package:visual/visual.dart';

const nums = [4, 8, 11, 15, 19, 22, 26, 29, 33, 37, 41, 44, 48, 52, 57];

Visual visual() => Visual(
  title: 'Binary search for 37',
  steps: ['Check 29', 'Check 44', 'Found 37'],
  look: 'studio',
);

Scene frame(Frame f) {
  final lows = [0, 8, 8];
  final highs = [14, 14, 10];
  final mids = [7, 11, 9];
  final lo = lows[f.step];
  final hi = highs[f.step];
  final mid = mids[f.step];
  final captions = [
    'Check the middle value, 29. 37 is bigger, so the left half is thrown away.',
    'Check the middle of what is left, 44. 37 is smaller, so the right half is thrown away.',
    'The middle of what is left is 37. It is found after three checks.',
  ];
  return Scene(
    caption: captions[f.step],
    parts: [
      Bars([
        for (var i = 0; i < nums.length; i++)
          Bar(
            'n$i',
            nums[i],
            label: '${nums[i]}',
            tone: i == mid
                ? (f.step == 2 ? 'good' : 'accent')
                : (i < lo || i > hi)
                    ? 'muted'
                    : 'main',
          ),
      ], max: 60, title: 'Sorted list of 15 numbers'),
    ],
    values: [
      Value('Range', 'indices $lo-$hi'),
      Value('Checks', f.step + 1),
    ],
  );
}