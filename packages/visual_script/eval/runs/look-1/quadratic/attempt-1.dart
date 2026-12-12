import 'dart:math';
import 'package:visual/visual.dart';

const b = 2.0;
const c = -3.0;

Visual visual() => Visual(
  title: 'The parabola y = ax² + bx + c',
  steps: ['Vertex', 'Crossings', 'Change a'],
  inputs: [Input('a', 'Coefficient a', 1, min: -2, max: 2)],
  look: 'studio',
);

List<P> curve(double a) {
  final pts = <P>[];
  for (var i = 0; i <= 72; i++) {
    final x = -12 + i * 0.25;
    final y = a * x * x + b * x + c;
    pts.add(P(x, y.clamp(-10.0, 10.0).toDouble()));
  }
  return pts;
}

Scene frame(Frame f) {
  final raw = f.number('a');
  final a = raw.abs() < 0.25 ? (raw < 0 ? -0.25 : 0.25) : raw;
  final vx = -b / (2 * a);
  final vy = c - b * b / (4 * a);
  final disc = b * b - 4 * a * c;
  final hasRoots = disc >= 0;
  final root = hasRoots ? sqrt(disc) : 0.0;

  return Scene(
    caption: [
      'The vertex is the turning point, at x = −b / 2a.',
      hasRoots
          ? 'The curve crosses the x axis where y = 0.'
          : 'There are no real crossings: the curve never reaches the x axis.',
      'Changing a stretches the curve; its sign sets whether it opens up or down. Dashed: a = 1.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('x', -12, 6),
        y: Axis('y', -10, 10),
        lines: [
          Line('curve', curve(a), label: 'y = ax² + 2x − 3', tone: 'main'),
          if (f.step == 2)
            Line('ref', curve(1), label: 'a = 1', tone: 'muted', dashed: true),
        ],
        dots: [
          Dot('v', P(vx, vy), label: 'Vertex', tone: 'accent'),
          if (f.step >= 1 && hasRoots)
            Dot('r1', P((-b + root) / (2 * a), 0), label: 'Crossing', tone: 'good'),
          if (f.step >= 1 && hasRoots)
            Dot('r2', P((-b - root) / (2 * a), 0), label: 'Crossing', tone: 'good'),
        ],
      ),
    ],
    values: [
      Value('a', a),
      Value('Vertex x', vx),
      Value('Vertex y', vy),
      Value('Discriminant', disc),
    ],
  );
}