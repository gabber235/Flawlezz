import 'dart:math';
import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The parabola y = ax² + bx + c',
  steps: ['The curve', 'The vertex', 'Where it crosses', 'Changing a'],
  inputs: [Input('a', 'Coefficient a', 1, min: -2, max: 2)],
  look: 'studio',
);

const double b = 2.0;
const double c = -3.0;

Scene frame(Frame f) {
  var a = f.number('a');
  if (a.abs() < 0.3) a = a < 0 ? -0.3 : 0.3; // keep it a real parabola

  final vx = -b / (2 * a);
  final vy = c - b * b / (4 * a);
  final disc = b * b - 4 * a * c;
  final hasRoots = disc >= 0;
  final r1 = hasRoots ? (-b - sqrt(disc)) / (2 * a) : 0.0;
  final r2 = hasRoots ? (-b + sqrt(disc)) / (2 * a) : 0.0;
  final r1Shown = hasRoots && r1.abs() <= 5;
  final r2Shown = hasRoots && r2.abs() <= 5;

  final pts = <P>[];
  for (var i = 0; i <= 60; i++) {
    final x = -5 + i * 10 / 60;
    final y = (a * x * x + b * x + c).clamp(-9.0, 9.0).toDouble();
    pts.add(P(x, y));
  }

  final rootText = !hasRoots
      ? 'none'
      : '${r1.toStringAsFixed(2)}, ${r2.toStringAsFixed(2)}';

  return Scene(
    caption: [
      'The graph of y = ax² + bx + c is a parabola. Drag a to reshape it.',
      'The vertex is the lowest point when a is positive, the highest when a is negative.',
      'Where the curve meets the x axis, y is zero: these are the roots. No roots means it misses the axis.',
      'A larger a makes the curve narrower, a smaller one wider. A negative a turns it upside down.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('x', -5, 5),
        y: Axis('y', -9, 9),
        lines: [Line('curve', pts, label: 'y = ax² + bx + c', tone: 'main')],
        dots: [
          if (f.step >= 1) Dot('vertex', P(vx, vy), label: 'Vertex', tone: 'accent'),
          if (f.step >= 2 && r1Shown) Dot('r1', P(r1, 0), label: 'Root', tone: 'good'),
          if (f.step >= 2 && r2Shown) Dot('r2', P(r2, 0), label: 'Root', tone: 'good'),
        ],
      ),
    ],
    values: [
      Value('a', a),
      if (f.step >= 1)
        Value('Vertex', '(${vx.toStringAsFixed(2)}, ${vy.toStringAsFixed(2)})'),
      if (f.step >= 2) Value('Roots', rootText),
    ],
  );
}