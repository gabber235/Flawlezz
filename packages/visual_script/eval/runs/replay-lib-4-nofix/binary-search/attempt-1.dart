import 'package:visual/visual.dart';

const nums = [2, 5, 8, 12, 16, 19, 23, 27, 31, 34, 37, 40, 44, 48, 52];

Visual visual() => Visual(
  title: 'Binary search for 37',
  steps: ['Whole list', 'Check middle', 'Check 40', 'Check 34', 'Found 37'],
  look: 'studio',
);

Scene frame(Frame f) {
  final lo = [0, 0, 8, 8, 10][f.step];
  final hi = [14, 14, 14, 10, 10][f.step];
  final mid = [-1, 7, 11, 9, 10][f.step];
  final captions = [
    'The list is sorted, so we can halve it at each check. Start with all 15 numbers.',
    'The middle number is 27. It is less than 37, so the left half is thrown away.',
    'The middle of what is left is 40. It is too big, so the right half is thrown away.',
    'The middle is 34. It is too small, so 37 must be the number to its right.',
    'The last number left is 37. It was found after four checks.',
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
                ? (f.step == 4 ? 'good' : 'accent')
                : (i >= lo && i <= hi ? 'main' : 'muted'),
          ),
      ], max: 52, title: 'Sorted list'),
    ],
    values: [
      Value('Checks', f.step),
      Value('Left to search', '${hi - lo + 1}'),
    ],
  );
}