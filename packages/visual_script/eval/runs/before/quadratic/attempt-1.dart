import 'dart:math';

import 'package:visual/visual.dart';

const double bCoef = 2;
const double cCoef = -3;

Visual visual() => Visual(
  title: 'The parabola y = a x² + b x + c',
  steps: ['Curve', 'Vertex', 'Crossings', 'Compare'],
  inputs: [Input('a', 'a', 1, min: -2, max: 2)],
);

// Graph units to box units. The x axis runs -6..6, the y axis about -5.6..5.6.
double sx(double x) => 80 + x * 12;
double sy(double y) => 50 - y * 8;

// a = 0 is a straight line, not a parabola, so keep |a| at least 0.5.
double effectiveA(double raw) {
  if (raw.abs() < 0.5) return raw < 0 ? -0.5 : 0.5;
  return raw;
}

// Split the curve into pieces that stay inside the view.
List<List<P>> curveRuns(double a) {
  final runs = <List<P>>[];
  var cur = <P>[];
  for (var i = 0; i <= 240; i++) {
    final x = -6 + i * 0.05;
    final y = a * x * x + bCoef * x + cCoef;
    if (y.abs() <= 5.6) {
      cur.add(P(sx(x), sy(y)));
    } else {
      if (cur.length > 1) runs.add(cur);
      cur = <P>[];
    }
  }
  if (cur.length > 1) runs.add(cur);
  return runs;
}

Scene frame(Frame f) {
  final raw = f.number('a');
  final a = effectiveA(raw);
  final nearZero = (raw - a).abs() > 1e-9;

  final vx = -bCoef / (2 * a);
  final vy = cCoef - bCoef * bCoef / (4 * a);
  final disc = bCoef * bCoef - 4 * a * cCoef;
  final vsx = sx(vx);
  final vsy = sy(vy);
  final labelY = (a > 0 ? vsy - 7 : vsy + 7).clamp(6.0, 94.0).toDouble();

  final roots = <double>[];
  if (disc >= 0) {
    final s = sqrt(disc);
    roots.add((-bCoef - s) / (2 * a));
    if (disc > 0) roots.add((-bCoef + s) / (2 * a));
  }
  final crossings = roots.length;

  final runs = curveRuns(a);
  final refRuns = curveRuns(1);

  final opens = a > 0 ? 'opens upward' : 'opens downward';
  final note = nearZero
      ? ' Near 0 is held at ±0.5, because a = 0 is a line.'
      : '';

  final captions = [
    'The curve y = a x² + 2x − 3 $opens. Use the slider to change a.',
    'The vertex is the lowest or highest point, at x = −b/(2a).',
    disc < 0
        ? 'No real crossings: b² − 4ac is negative, so the curve misses the x axis.'
        : 'The curve crosses the x axis where a x² + 2x − 3 = 0.',
    'Grey shows a = 1. Larger |a| makes the curve narrower; smaller |a| makes it wider; negative a flips it.',
  ];

  return Scene(
    caption: captions[f.step] + (f.step == 0 ? note : ''),
    parts: [
      Sketch([
        Seg('xaxis', P(4, 50), P(156, 50), tone: 'muted', arrow: true),
        Seg('yaxis', P(80, 4), P(80, 96), tone: 'muted', arrow: true),
        Label('xl', P(153, 44), 'x', tone: 'muted'),
        Label('yl', P(86, 6), 'y', tone: 'muted'),
        for (var i = 0; i < runs.length; i++)
          Poly('curve$i', runs[i], tone: 'main'),
        if (f.step == 3)
          for (var i = 0; i < refRuns.length; i++)
            Poly('ref$i', refRuns[i], tone: 'muted'),
        if (f.step == 3) Label('reflab', P(136, 16), 'a = 1', tone: 'muted'),
        if (f.step >= 1) ...[
          Seg('axis', P(vsx, 4), P(vsx, 96), tone: 'muted', dashed: true),
          Circle('vertex', P(vsx, vsy), 2.2, tone: 'accent'),
          Label('vlab', P(vsx, labelY), 'vertex'),
        ],
        if (f.step >= 2)
          for (var i = 0; i < roots.length; i++)
            if (roots[i].abs() <= 6)
              Circle('root$i', P(sx(roots[i]), 50), 2.5, tone: 'good'),
      ]),
    ],
    values: [
      Value('a used', a),
      Value('vertex x', vx.toStringAsFixed(2)),
      Value('vertex y', vy.toStringAsFixed(2)),
      Value('crossings', crossings),
    ],
  );
}