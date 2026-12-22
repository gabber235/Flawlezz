import 'dart:math';
import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The graph of y = ax² + bx + c',
  steps: ['The curve', 'The vertex', 'Where it crosses'],
  inputs: [Input('a', 'Coefficient a', 1, min: -1.5, max: 1.5)],
  look: 'studio',
);

Scene frame(Frame f) {
  var a = f.number('a');
  if (a.abs() < 0.05) a = a < 0 ? -0.05 : 0.05;
  const b = 2.0;
  const c = -1.0;
  double yOf(double x) => a * x * x + b * x + c;
  bool inside(double x, double yv) => x >= -6 && x <= 6 && yv >= -8 && yv <= 8;

  // Split the curve into pieces wherever it leaves the window.
  final segs = <List<P>>[<P>[]];
  for (var i = 0; i <= 120; i++) {
    final x = -6 + i * 0.1;
    final v = yOf(x);
    if (inside(x, v)) {
      segs.last.add(P(x, v));
    } else if (segs.last.isNotEmpty) {
      segs.add(<P>[]);
    }
  }

  final vx = -b / (2 * a);
  final vy = yOf(vx);
  final disc = b * b - 4 * a * c;
  final roots = <double>[];
  if (disc >= 0) {
    final s = sqrt(disc);
    roots.add((-b - s) / (2 * a));
    roots.add((-b + s) / (2 * a));
  }

  final vertexDots = <Dot>[
    if (f.step >= 1 && inside(vx, vy))
      Dot('vertex', P(vx, vy), label: 'Vertex', tone: 'accent'),
  ];
  final rootDots = <Dot>[
    if (f.step >= 2)
      for (var i = 0; i < roots.length; i++)
        if (roots[i] >= -6 && roots[i] <= 6)
          Dot('root$i', P(roots[i], 0),
              label: 'x${i + 1} = ${roots[i].toStringAsFixed(2)}', tone: 'good'),
  ];

  return Scene(
    caption: [
      'The graph of y = ax² + bx + c is a parabola. A positive a opens it upward; a negative a opens it downward.',
      'The vertex is the lowest or highest point, at x = −b/(2a).',
      'The curve crosses the x axis where y = 0. The discriminant b² − 4ac decides how many crossings there are.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('x', -6, 6),
        y: Axis('y', -8, 8),
        lines: <Line>[
          for (var k = 0; k < segs.length; k++)
            if (segs[k].length > 1)
              Line('seg$k', segs[k], label: k == 0 ? 'curve' : '', tone: 'main'),
          if (f.step >= 1 && vx >= -6 && vx <= 6)
            Line('axis', [P(vx, -8), P(vx, 8)],
                label: 'x = −b/2a', tone: 'muted', dashed: true),
        ],
        dots: [...vertexDots, ...rootDots],
      ),
    ],
    values: [
      Value('Opens', a > 0 ? 'upward' : 'downward'),
      Value('Vertex', '(${vx.toStringAsFixed(2)}, ${vy.toStringAsFixed(2)})'),
      Value('Crossings', disc > 0 ? 2 : (disc == 0 ? 1 : 0)),
    ],
  );
}