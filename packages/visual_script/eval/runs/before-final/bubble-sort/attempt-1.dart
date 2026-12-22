import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Bubble sort',
  steps: [
    'Compare 5 and 2',
    'Compare 5 and 8',
    'Compare 8 and 1',
    'Compare 8 and 9',
    'Compare 9 and 3',
    'Compare 2 and 5',
    'Compare 5 and 1',
    'Compare 5 and 8',
    'Compare 8 and 3',
    'Compare 2 and 1',
    'Compare 2 and 5',
    'Compare 5 and 3',
  ],
  inputs: [],
);

class _Step {
  final int i; // compared pair is (i, i + 1)
  final bool swapped;
  final List<int> after; // array after this step
  final int settledFrom; // indices >= this are in final place
  const _Step(this.i, this.swapped, this.after, this.settledFrom);
}

const List<_Step> _steps = [
  _Step(0, true, [2, 5, 8, 1, 9, 3], 6),
  _Step(1, false, [2, 5, 8, 1, 9, 3], 6),
  _Step(2, true, [2, 5, 1, 8, 9, 3], 6),
  _Step(3, false, [2, 5, 1, 8, 9, 3], 6),
  _Step(4, true, [2, 5, 1, 8, 3, 9], 6),
  _Step(0, false, [2, 5, 1, 8, 3, 9], 5),
  _Step(1, true, [2, 1, 5, 8, 3, 9], 5),
  _Step(2, false, [2, 1, 5, 8, 3, 9], 5),
  _Step(3, true, [2, 1, 5, 3, 8, 9], 5),
  _Step(0, true, [1, 2, 5, 3, 8, 9], 4),
  _Step(1, false, [1, 2, 5, 3, 8, 9], 4),
  _Step(2, true, [1, 2, 3, 5, 8, 9], 0),
];

const List<String> _captions = [
  'Compare 5 and 2. They are out of order, so swap them.',
  'Compare 5 and 8. They are in order, so leave them.',
  'Compare 8 and 1. They are out of order, so swap them.',
  'Compare 8 and 9. They are in order, so leave them.',
  'Compare 9 and 3. Out of order, so swap. The 9 has reached the end.',
  'Second pass. Compare 2 and 5. They are in order, so leave them.',
  'Compare 5 and 1. Out of order, so swap them.',
  'Compare 5 and 8. They are in order, so leave them.',
  'Compare 8 and 3. Out of order, so swap. The 8 settles beside the 9.',
  'Third pass. Compare 2 and 1. Out of order, so swap them.',
  'Compare 2 and 5. They are in order, so leave them.',
  'Compare 5 and 3. Out of order, so swap. The list is sorted. A final pass with no swaps is skipped.',
];

Scene frame(Frame f) {
  final k = f.step;
  final s = _steps[k];

  var swaps = 0;
  for (var j = 0; j <= k; j++) {
    if (_steps[j].swapped) swaps++;
  }

  final parts = <Shape>[
    Seg('base', P(10, 88), P(150, 88), tone: 'muted'),
  ];

  for (var i = 0; i < s.after.length; i++) {
    final v = s.after[i];
    final h = v * 6.0;
    final x = 14.0 + i * 20.0;

    final String tone;
    if (i == s.i || i == s.i + 1) {
      tone = 'accent';
    } else if (i >= s.settledFrom) {
      tone = 'good';
    } else {
      tone = 'main';
    }

    parts.add(Rect('b$v', P(x, 88 - h), 14, h, tone: tone));
    parts.add(Label('l$v', P(x + 7, 88 - h - 6), '$v'));
  }

  return Scene(
    caption: _captions[k],
    parts: [Sketch(parts)],
    values: [
      Value('Comparisons', k + 1),
      Value('Swaps', swaps),
    ],
  );
}