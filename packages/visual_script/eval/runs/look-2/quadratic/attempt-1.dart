import 'dart:math';
import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Graph of y = ax² + bx + c',
  steps: ['The parabola', 'Vertex', 'Crossings', 'Effect of a'],
  inputs: [Input('a', 'Coefficient a', 1, min: -1, max: 2)],
  look: 'studio',
);

const double b = 0;
const double c = -3;

Scene frame(Frame f) {
  final a = f.number('a');

  // Keep only the part of the curve inside the visible y range.
  final pts = <P>[];
  for (var x = -3.5; x <= 3.5001; x += 0.1) {
    final y = a * x * x + b * x + c;
    if (y >= -4 && y <= 12) pts.add(P(x, y));
  }

  // Solve ax² + c = 0 for the x intercepts (only when a > 0).
  final hasRoots = a > 0;
  final r = hasRoots ? sqrt(-c / a) : 0.0;
  final inView = hasRoots && r <= 3.5;

  return Scene(
    caption: [
      'y = ax² + bx + c, with b = 0 and c = −3. Drag the handle to change a.',
      'The vertex is the lowest point when a is positive. Here it is (0, c).',
      'The curve crosses the x axis where y = 0, at x = ±√(−c/a). This needs a > 0.',
      'A larger a makes the curve narrower. A negative a turns it downwards.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('x', -3.5, 3.5),
        y: Axis('y', -4, 12),
        lines: [
          Line('curve', pts, label: 'y = ax² − 3', tone: f.step == 3 ? 'accent' : 'main'),
        ],
        dots: [
          Dot('handle', P(1, a - 3),
              label: 'a = ${a.toStringAsFixed(2)}', tone: 'accent', grab: 'a'),
          Dot('vertex', P(0, c),
              label: 'Vertex (0, −3)', tone: f.step == 1 ? 'accent' : 'muted'),
          if (inView)
            Dot('r1', P(-r, 0),
                label: 'x = −${r.toStringAsFixed(2)}',
                tone: f.step == 2 ? 'good' : 'muted'),
          if (inView)
            Dot('r2', P(r, 0),
                label: 'x = ${r.toStringAsFixed(2)}',
                tone: f.step == 2 ? 'good' : 'muted'),
        ],
      ),
    ],
    values: [
      Value('a', double.parse(a.toStringAsFixed(2))),
      Value('Vertex y', c),
      Value('Crossings', inView ? 2 : 0),
    ],
  );
}