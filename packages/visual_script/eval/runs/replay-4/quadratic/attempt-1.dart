import 'dart:math';

import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Parabola y = ax² + bx + c',
  steps: ['The curve', 'Vertex', 'Crossings', 'Shape from a'],
  inputs: [Input('a', 'Coefficient a', 0.5, min: -2, max: 2)],
  look: 'studio',
);

Scene frame(Frame f) {
  const b = 2.0;
  const c = -3.0;
  var a = f.number('a');
  // Keep |a| away from zero so the graph stays a parabola.
  if (a.abs() < 0.5) a = a < 0 ? -0.5 : 0.5;

  double y(double x) => a * x * x + b * x + c;
  bool inX(double x) => x >= -6 && x <= 6;

  final vx = -b / (2 * a);
  final vy = y(vx);
  final disc = b * b - 4 * a * c;
  final hasRoots = disc >= 0;
  final r1 = hasRoots ? (-b + sqrt(disc)) / (2 * a) : 0.0;
  final r2 = hasRoots ? (-b - sqrt(disc)) / (2 * a) : 0.0;

  final pts = <P>[];
  for (double x = -6; x <= 6.001; x += 0.1) {
    final yy = y(x);
    if (yy >= -10 && yy <= 10) pts.add(P(x, yy));
  }

  final caption = f.step == 0
      ? 'Changing a bends the curve. b = 2 and c = -3 stay fixed.'
      : f.step == 1
          ? 'The vertex is the turning point: x = ${vx.toStringAsFixed(2)}, y = ${vy.toStringAsFixed(2)}.'
          : f.step == 2
              ? (hasRoots
                  ? 'The curve crosses the x axis at two points, where y = 0.'
                  : 'No crossings: the curve stays below the x axis.')
              : (a > 0
                  ? 'a > 0 opens upward. Larger a makes the curve narrower.'
                  : 'a < 0 opens downward. The grey curve y = x² is for comparison.');

  return Scene(
    caption: caption,
    parts: [
      Chart(
        x: Axis('x', -6, 6),
        y: Axis('y', -10, 10),
        lines: [
          Line('curve', pts, label: 'y = ax² + bx + c', tone: 'main'),
          if (f.step == 3)
            Line(
              'ref',
              <P>[for (double x = -4; x <= 4.001; x += 0.1) if (x * x <= 10) P(x, x * x)],
              label: 'y = x²',
              tone: 'muted',
              dashed: true,
            ),
        ],
        dots: [
          if (f.step >= 1)
            Dot('vertex', P(vx, vy), label: 'Vertex', tone: 'accent'),
          if (f.step >= 2 && hasRoots && inX(r1))
            Dot('r1', P(r1, 0), label: 'x≈${r1.toStringAsFixed(2)}', tone: 'good'),
          if (f.step >= 2 && hasRoots && inX(r2))
            Dot('r2', P(r2, 0), label: 'x≈${r2.toStringAsFixed(2)}', tone: 'good'),
        ],
      ),
    ],
    values: [
      Value('a', a),
      Value('Vertex x', vx),
      Value('Vertex y', vy),
      Value('Crossings', hasRoots ? 2 : 0),
    ],
  );
}