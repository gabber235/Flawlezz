import 'package:visual/visual.dart';

// Bubble sort on 5, 2, 8, 1, 9, 3. Each step compares one neighbouring pair
// and swaps it when the left value is larger. The list is sorted after 12
// comparisons, so the visual stops there.

class _Action {
  final int pass; // 1 based
  final int left; // left value before the step
  final int right; // right value before the step
  final bool swap;
  final List<int> after; // list once this step is done

  _Action(this.pass, this.left, this.right, this.swap, this.after);
}

List<_Action> _buildActions() {
  final list = <int>[5, 2, 8, 1, 9, 3];
  final out = <_Action>[];
  for (var pass = 0; pass < list.length - 1; pass++) {
    for (var i = 0; i < list.length - 1 - pass; i++) {
      final left = list[i];
      final right = list[i + 1];
      final swap = left > right;
      if (swap) {
        list[i] = right;
        list[i + 1] = left;
      }
      out.add(_Action(pass + 1, left, right, swap, List<int>.from(list)));
    }
  }
  return out.take(12).toList();
}

final List<_Action> _actions = _buildActions();

final List<int> _sorted = [1, 2, 3, 5, 8, 9];

Visual visual() => Visual(
  title: 'Bubble sort',
  steps: [
    for (final a in _actions) 'Pass ${a.pass}: compare ${a.left} and ${a.right}',
  ],
  look: 'studio',
);

Scene frame(Frame f) {
  final a = _actions[f.step];

  var swaps = 0;
  for (var k = 0; k <= f.step; k++) {
    if (_actions[k].swap) swaps++;
  }

  var caption = a.swap
      ? 'Compare ${a.left} and ${a.right}. ${a.left} is larger, so swap them.'
      : 'Compare ${a.left} and ${a.right}. They are in order, so leave them.';
  if (f.step == _actions.length - 1) {
    caption = '$caption The list is now sorted.';
  }

  final cells = [
    for (final v in a.after)
      Node(
        'n$v',
        '$v',
        shape: 'box',
        tone: (v == a.left || v == a.right)
            ? 'accent'
            : (_sorted.indexOf(v) == a.after.indexOf(v) ? 'good' : 'main'),
      ),
  ];

  return Scene(
    caption: caption,
    parts: [
      Diagram(
        things: cells,
        layout: 'row',
      ),
    ],
    values: [
      Value('Pass', a.pass),
      Value('Comparisons', f.step + 1),
      Value('Swaps', swaps),
    ],
  );
}