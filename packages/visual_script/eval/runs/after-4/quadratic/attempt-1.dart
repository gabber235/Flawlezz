import 'dart:math';

import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The parabola y = ax² + bx + c',
  steps: ['Vertex', 'Crossings', 'Shape of a'],
  inputs: [Input('a', 'Coefficient a', 1, min: -2, max: 2)],
  look: 'studio',
);

const double b = -2;
const double c = -3;

bool inX(double x) => x >= -4 && x <= 10;

List<P> curve(double a) {
  final pts = <P>[];
  for (var i = 0; i <= 140; i++) {
    final x = -4 + i * 0.1;
    final y = a * x * x + b * x + c;
    if (y.abs() <= 10) pts.add(P(x, y));
  }
  return pts;
}

Scene frame(Frame f) {
  final a0 = f.number('a');
  // Keep a away from zero so the vertex formula stays finite.
  final a = a0.abs() < 0.25 ? (a0 < 0 ? -0.25 : 0.25) : a0;

  final vx = -b / (2 * a);
  final vy = c - b * b / (4 * a);
  final disc = b * b - 4 * a * c;
  final sq = disc >= 0 ? sqrt(disc) : 0.0;
  final r1 = (-b + sq) / (2 * a);
  final r2 = (-b - sq) / (2 * a);
  final roots = disc >= 0 ? [r1, r2].where(inX).toList() : <double>[];

  final caption = [
    'The vertex is the turning point, at x = ${vx.toStringAsFixed(2)}.',
    disc < 0
        ? 'No crossings: the curve stays on one side of the x axis.'
        : 'Setting y = 0 gives the crossings at x = ${r1.toStringAsFixed(2)} and x = ${r2.toStringAsFixed(2)}.',
    'Larger |a| makes the curve narrower; a negative a turns it upside down. The faint curve is a = 1.',
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      Chart(
        x: Axis('x', -4, 10),
        y: Axis('y', -10, 10),
        lines: <Line>[
          Line('curve', curve(a),
              label: 'y = ax² + bx + c',
              tone: f.step == 2 ? 'accent' : 'main'),
          if (f.step == 2)
            Line('ref', curve(1), label: 'a = 1', tone: 'muted', dashed: true),
        ],
        dots: <Dot>[
          Dot('vertex', P(vx, vy), label: 'Vertex', tone: 'accent'),
          if (f.step >= 1)
            for (var i = 0; i < roots.length; i++)
              Dot('root$i', P(roots[i], 0), label: 'Root', tone: 'good'),
        ],
      ),
    ],
    values: [
      Value('a', a0),
      Value('Vertex x', vx),
      Value('Vertex y', vy),
      Value('Crossings', roots.length.toDouble()),
    ],
  );
}