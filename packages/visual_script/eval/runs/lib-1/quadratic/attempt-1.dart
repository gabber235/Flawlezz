import 'dart:math';

import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Graph of y = ax² + bx + c',
  steps: ['The curve', 'Vertex', 'Crossings', 'Changing a'],
  inputs: [Input('a', 'Coefficient a', 1, min: -2, max: 2)],
  look: 'studio',
);

Scene frame(Frame f) {
  final a0 = f.number('a');
  final a = a0.abs() < 0.05 ? 0.05 : a0; // keep a away from 0
  const b = 2.0;
  const c = -3.0;

  final vx = -b / (2 * a);
  final vy = c - b * b / (4 * a);
  final disc = b * b - 4 * a * c;
  final vertexVisible = vx.abs() <= 5 && vy.abs() <= 6;
  final hasRoots = disc >= 0;
  final r1 = hasRoots ? (-b + sqrt(disc)) / (2 * a) : 0.0;
  final r2 = hasRoots ? (-b - sqrt(disc)) / (2 * a) : 0.0;
  final root1Visible = hasRoots && r1.abs() <= 5;
  final root2Visible = hasRoots && r2.abs() <= 5;

  final pts = <P>[];
  for (var i = 0; i <= 120; i++) {
    final x = -5 + i * 10 / 120;
    final y = a * x * x + b * x + c;
    if (y.abs() <= 6) pts.add(P(x, y));
  }

  final lines = <Line>[
    Line('curve', pts, label: 'y = ax² + bx + c', tone: 'main'),
    if (f.step >= 1 && vertexVisible)
      Line('axis', [P(vx, -6), P(vx, 6)], label: 'Axis', tone: 'muted', dashed: true),
  ];

  final dots = <Dot>[
    if (f.step >= 1 && vertexVisible)
      Dot('vertex', P(vx, vy), label: 'Vertex', tone: 'accent'),
    if (f.step >= 2 && root1Visible)
      Dot('r1', P(r1, 0), label: 'Root', tone: 'good'),
    if (f.step >= 2 && root2Visible)
      Dot('r2', P(r2, 0), label: 'Root', tone: 'good'),
  ];

  return Scene(
    caption: [
      'The graph of y = ax² + bx + c is a parabola. Here b = 2 and c = −3.',
      'The vertex is the lowest or highest point. Its x is −b/(2a), shown by the dashed axis.',
      'The curve crosses the x axis where y = 0, at the roots of ax² + bx + c = 0.',
      'Drag a: positive a opens the curve upward, negative a opens it downward. Larger |a| makes it narrower.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('x', -5, 5),
        y: Axis('y', -6, 6),
        lines: lines,
        dots: dots,
      ),
    ],
    values: [
      Value('a', double.parse(a.toStringAsFixed(2))),
      Value('Opens', a > 0 ? 'upward' : 'downward'),
      Value('Roots', !hasRoots ? 'none' : (disc == 0 ? 'one' : 'two')),
    ],
  );
}