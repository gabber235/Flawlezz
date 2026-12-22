import 'package:visual/visual.dart';

// Bubble sort on 5, 2, 8, 1, 9, 3.
// Each step compares one neighbouring pair and swaps it if it is out of order.
// The app allows at most 12 steps, so only the first 12 comparisons are shown
// (passes 1 to 3). The remaining 3 comparisons would find nothing to swap, and
// the last step says the list is sorted.

class _Step {
  _Step({
    required this.pass,
    required this.j,
    required this.left,
    required this.right,
    required this.swapped,
    required this.after,
    required this.settled,
  });

  final int pass;
  final int j;
  final int left;
  final int right;
  final bool swapped;
  final List<int> after;
  // How many of the largest values are in their final places after this step.
  final int settled;
}

List<_Step> _simulate() {
  final a = [5, 2, 8, 1, 9, 3];
  final n = a.length;
  final out = <_Step>[];
  for (var pass = 0; pass < n - 1; pass++) {
    for (var j = 0; j < n - 1 - pass; j++) {
      final left = a[j];
      final right = a[j + 1];
      final swapped = left > right;
      if (swapped) {
        a[j] = right;
        a[j + 1] = left;
      }
      final passEnds = j == n - 2 - pass;
      out.add(_Step(
        pass: pass,
        j: j,
        left: left,
        right: right,
        swapped: swapped,
        after: List.of(a),
        settled: pass + (passEnds ? 1 : 0),
      ));
    }
  }
  return out;
}

final List<_Step> _steps = _simulate().take(12).toList();

double _x(int i) => 5 + i * 26.0;

String _tone(int i, _Step s, bool last) {
  if (!last && (i == s.j || i == s.j + 1)) return 'accent';
  if (last || i >= s.after.length - s.settled) return 'good';
  return 'main';
}

String _caption(_Step s, bool last) {
  final n = s.after.length;
  final buf = StringBuffer(
    'Pass ${s.pass + 1}: compare ${s.left} and ${s.right}. ',
  );
  buf.write(s.swapped
      ? 'They are out of order, so swap them.'
      : 'They are in order, so leave them.');
  if (s.settled > s.pass) {
    buf.write(' ${s.after[n - s.settled]} is now in its final place.');
  }
  if (last) buf.write(' The list is now sorted.');
  return buf.toString();
}

Visual visual() => Visual(
      title: 'Bubble sort',
      steps: [for (final s in _steps) '${s.left} vs ${s.right}'],
      inputs: [],
    );

Scene frame(Frame f) {
  final s = _steps[f.step];
  final last = f.step == _steps.length - 1;
  final n = s.after.length;
  final j = s.j;
  final swapsSoFar = _steps.take(f.step + 1).where((x) => x.swapped).length;

  return Scene(
    caption: _caption(s, last),
    parts: [
      Sketch([
        for (var i = 0; i < n; i++)
          Rect('b${s.after[i]}', P(_x(i), 30), 20, 22,
              tone: _tone(i, s, last), fill: true),
        for (var i = 0; i < n; i++)
          Label('n${s.after[i]}', P(_x(i) + 10, 41), '${s.after[i]}',
              tone: _tone(i, s, last)),
        if (!last) ...[
          Seg('pair', P(_x(j) + 10, 58), P(_x(j + 1) + 10, 58),
              tone: 'accent'),
          Label('action', P(_x(j) + 23, 66),
              s.swapped ? 'swap' : 'keep', tone: 'accent'),
        ],
      ]),
    ],
    values: [
      Value('Pass', s.pass + 1),
      Value('Swaps', swapsSoFar),
    ],
  );
}