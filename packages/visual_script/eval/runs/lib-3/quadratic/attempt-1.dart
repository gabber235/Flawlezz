import 'dart:math';
import 'package:visual/visual.dart';

const bb = 2.0;
const cc = -3.0;

Visual visual() => Visual(
  title: 'Parabola y = ax² + bx + c',
  steps: ['The curve', 'The vertex', 'The x intercepts'],
  inputs: [Input('a', 'Coefficient a', 1, min: -1, max: 1)],
  look: 'studio',
);

double clampY(double v) => v < -10 ? -10 : (v > 10 ? 10 : v);

Scene frame(Frame f) {
  final raw = f.number('a');
  // Keep a away from zero so the curve stays a parabola.
  final a = raw >= 0 ? max(raw, 0.1) : min(raw, -0.1);
  double y(double x) => a * x * x + bb * x + cc;

  final vx = -bb / (2 * a);
  final vy = y(vx);
  final disc = bb * bb - 4 * a * cc;

  final pts = <P>[];
  for (var i = 0; i <= 40; i++) {
    final x = -4 + i * 0.2;
    pts.add(P(x, clampY(y(x))));
  }

  final showVertex = f.step >= 1 && vx.abs() <= 4 && vy.abs() <= 10;
  final dots = <Dot>[];
  if (showVertex) {
    dots.add(Dot('vertex', P(vx, vy), label: 'Vertex', tone: 'accent'));
  }

  var rootText = 'none';
  if (f.step >= 2 && disc >= 0) {
    final sq = sqrt(disc);
    final r1 = (-bb - sq) / (2 * a);
    final r2 = (-bb + sq) / (2 * a);
    final roots = [r1, r2]..sort();
    rootText = disc == 0
        ? 'one: x = ${roots[0].toStringAsFixed(2)}'
        : '${roots[0].toStringAsFixed(2)}, ${roots[1].toStringAsFixed(2)}';
    for (final r in [r1, r2]) {
      if (r.abs() <= 4) {
        dots.add(Dot('root${r.hashCode}', P(r, 0), label: 'Root', tone: 'good'));
      }
    }
  } else if (f.step >= 2) {
    rootText = 'none (no x crossing)';
  }

  final captions = [
    'Changing a bends the curve. Here b = 2 and c = -3 stay fixed.',
    'The vertex is the lowest or highest point, at x = -b / (2a).',
    'The curve crosses the x axis where y = 0, at the roots of ax² + bx + c.',
  ];

  return Scene(
    caption: captions[f.step],
    parts: [
      Chart(
        x: Axis('x', -4, 4),
        y: Axis('y', -10, 10),
        lines: [Line('curve', pts, label: 'y = ax² + bx + c', tone: 'main')],
        dots: dots,
      ),
    ],
    values: [
      Value('a', a),
      Value('Opens', a > 0 ? 'upward' : 'downward'),
      if (f.step >= 1)
        Value('Vertex', '(${vx.toStringAsFixed(2)}, ${vy.toStringAsFixed(2)})'),
      if (f.step >= 2) Value('x intercepts', rootText),
    ],
  );
}