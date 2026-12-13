import 'package:visual/visual.dart';

const nums = [4, 8, 12, 15, 19, 23, 27, 31, 37, 41, 46, 52, 58, 63, 70];
const los = [0, 8, 8, 8];
const his = [14, 14, 10, 8];
const mids = [7, 11, 9, 8];

Visual visual() => Visual(
  title: 'Binary search for 37',
  steps: [
    'Check 31: too small',
    'Check 52: too big',
    'Check 41: too big',
    'Check 37: found',
  ],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;
  final lo = los[s];
  final hi = his[s];
  final mid = mids[s];
  final found = nums[mid] == 37;
  final captions = [
    'Check the middle, 31. It is less than 37, so the lower half is thrown away.',
    'Check the middle, 52. It is more than 37, so the upper half is thrown away.',
    'Check the middle, 41. It is more than 37, so the upper half of what remains is thrown away.',
    'Check the middle, 37. It matches, so the search stops after 4 checks.',
  ];

  return Scene(
    caption: captions[s],
    parts: [
      Bars(
        [
          for (var i = 0; i < nums.length; i++)
            Bar(
              'n$i',
              nums[i],
              label: '${nums[i]}',
              tone: i == mid
                  ? (found ? 'good' : 'accent')
                  : (i < lo || i > hi ? 'muted' : 'main'),
            ),
        ],
        max: 70,
        title: 'Sorted list, index 0 to 14',
      ),
    ],
    values: [
      Value('Middle index', mid),
      Value('Checks', s + 1),
      Value('Search range', '$lo to $hi'),
    ],
  );
}