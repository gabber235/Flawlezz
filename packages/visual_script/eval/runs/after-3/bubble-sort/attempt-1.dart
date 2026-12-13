import 'package:visual/visual.dart';

// Each operation is one comparison or one swap of an adjacent pair.
// There are 22 operations, more than the 12-step limit, so a slider moves
// through them instead.

class _Ev {
  final List<int> arr; // array after this operation
  final int i; // left index of the compared pair
  final int a, b; // values compared
  final bool swap;
  final int settled; // cells at the right end already in final place
  _Ev(this.arr, this.i, this.a, this.b, this.swap, this.settled);
}

List<_Ev> _events() {
  final arr = [5, 2, 8, 1, 9, 3];
  final n = arr.length;
  final out = <_Ev>[];
  for (var p = 0; p < n - 1; p++) {
    for (var i = 0; i < n - 1 - p; i++) {
      final a = arr[i], b = arr[i + 1];
      out.add(_Ev(List<int>.of(arr), i, a, b, false, p));
      if (a > b) {
        arr[i] = b;
        arr[i + 1] = a;
        out.add(_Ev(List<int>.of(arr), i, a, b, true, p));
      }
    }
  }
  return out;
}

Visual visual() => Visual(
  title: 'Bubble sort',
  steps: ['Compare and swap'],
  inputs: [Input('op', 'Operation', 0, min: 0, max: 22)],
);

Scene frame(Frame f) {
  final evs = _events();
  final k = f.integer('op').clamp(0, evs.length);
  final done = k == evs.length;
  final e = k == 0 ? null : evs[k - 1];
  final cur = e == null ? [5, 2, 8, 1, 9, 3] : e.arr;
  final n = cur.length;
  final settled = e == null ? 0 : e.settled;

  final things = <Thing>[];
  for (var i = 0; i < n; i++) {
    final v = cur[i];
    final active = e != null && !done && (i == e.i || i == e.i + 1);
    var tone = 'main';
    if (done || i >= n - settled) tone = 'good';
    if (active) tone = 'accent';
    things.add(Node('v$v', '$v', at: P(i * 1.4, 0), tone: tone));
  }

  final taken = evs.take(k);
  final comparisons = taken.where((x) => !x.swap).length;
  final swaps = taken.where((x) => x.swap).length;

  final caption = e == null
      ? 'Start with 5, 2, 8, 1, 9, 3.'
      : done
          ? 'Sorted. The largest values have bubbled to the end.'
          : e.swap
              ? '${e.a} is larger than ${e.b}, so they swap places.'
              : '${e.a} is not larger than ${e.b}, so they stay put.';

  return Scene(
    caption: caption,
    parts: [Diagram(things: things, links: <Link>[])],
    values: [
      Value('Comparisons', comparisons.toDouble()),
      Value('Swaps', swaps.toDouble()),
    ],
  );
}