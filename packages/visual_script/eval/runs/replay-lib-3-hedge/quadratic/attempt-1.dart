import 'dart:math';
import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The parabola y = ax² + bx + c',
  steps: ['The curve', 'Vertex', 'x axis crossings', 'Change a'],
  inputs: [Input('a', 'Coefficient a', 1.0, min: 0.5, max: 2.0)],
  look: 'studio',
);

Scene frame(Frame f) {
  const b = 2.0, c = -3.0;
  final a = f.number('a');
  double y(double x) => a * x * x + b * x + c;

  final xv = -b / (2 * a);
  final yv = y(xv);
  final d = sqrt(b * b - 4 * a * c);
  final r1 = (-b + d) / (2 * a);
  final r2 = (-b - d) / (2 * a);
  String hi(int i) => f.step == i ? 'accent' : 'main';

  final curve = [
    for (var i = 0; i <= 60; i++)
      P(-6 + i * 0.2, y(-6 + i * 0.2).clamp(-8.0, 8.0).toDouble()),
  ];

  return Scene(
    caption: [
      'y = ax² + bx + c draws a parabola. Here b = 2 and c = -3 stay fixed.',
      'The vertex is the lowest point when a is positive, at x = -b/(2a).',
      'The curve crosses the x axis where y = 0. These are the roots.',
      'Drag a: larger a narrows the curve, and the vertex and roots move.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('x', -6, 6),
        y: Axis('y', -8, 8),
        lines: [
          Line('zero', [P(-6, 0), P(6, 0)], label: '', tone: 'muted', dashed: true),
          Line('curve', curve, label: 'y = ax² + bx + c', tone: f.step == 3 ? 'accent' : 'main'),
        ],
        dots: [
          if (f.step >= 1) Dot('vertex', P(xv, yv), label: 'Vertex', tone: hi(1)),
          if (f.step >= 2) Dot('r1', P(r1, 0), label: 'Root', tone: 'accent'),
          if (f.step >= 2) Dot('r2', P(r2, 0), label: 'Root', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('a', a),
      if (f.step >= 1)
        Value('Vertex', '(${xv.toStringAsFixed(2)}, ${yv.toStringAsFixed(2)})'),
      if (f.step >= 2)
        Value('Roots', '${r2.toStringAsFixed(2)} and ${r1.toStringAsFixed(2)}'),
    ],
  );
}