import 'dart:math';
import 'package:visual/visual.dart';

const double bCoef = 2;
const double cCoef = -3;

Visual visual() => Visual(
  title: 'Graph of y = ax² + bx + c',
  steps: ['Vertex', 'Crossings', 'Effect of a'],
  inputs: [Input('a', 'Coefficient a', 1, min: -2, max: 2)],
  look: 'studio',
);

Scene frame(Frame f) {
  var a = f.number('a');
  if (a.abs() < 0.5) a = a < 0 ? -0.5 : 0.5; // keep it a real parabola

  double curve(double k, double x) => k * x * x + bCoef * x + cCoef;

  List<P> plot(double k) {
    final pts = <P>[];
    for (var i = 0; i <= 120; i++) {
      final x = -6 + i * 0.1;
      final y = curve(k, x);
      if (y.abs() <= 15) pts.add(P(x, y));
    }
    return pts;
  }

  final vx = -bCoef / (2 * a);
  final vy = curve(a, vx);
  final disc = bCoef * bCoef - 4 * a * cCoef;
  final hasRoots = disc >= 0;
  final root1 = hasRoots ? (-bCoef + sqrt(disc)) / (2 * a) : 0.0;
  final root2 = hasRoots ? (-bCoef - sqrt(disc)) / (2 * a) : 0.0;
  final showRoots = f.step >= 1 && hasRoots;

  String hi(int i) => f.step == i ? 'accent' : 'main';

  return Scene(
    caption: [
      'The vertex is the turning point, at x = ${vx.toStringAsFixed(2)}.',
      hasRoots
          ? 'The curve crosses the x axis at two points, where y = 0.'
          : 'This curve never reaches the x axis.',
      'a sets how wide the curve is and whether it opens up or down.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('x', -6, 6),
        y: Axis('y', -15, 15),
        lines: [
          Line('curve', plot(a), label: 'y = ax² + bx + c', tone: hi(2)),
          if (f.step == 2) Line('ref', plot(1), label: 'a = 1', tone: 'muted'),
        ],
        dots: [
          Dot('vertex', P(vx, vy), label: 'Vertex', tone: 'accent'),
          if (showRoots)
            Dot('root1', P(root1, 0),
                label: 'x ≈ ${root1.toStringAsFixed(2)}', tone: 'good'),
          if (showRoots)
            Dot('root2', P(root2, 0),
                label: 'x ≈ ${root2.toStringAsFixed(2)}', tone: 'good'),
        ],
      ),
    ],
    values: [
      Value('a', a),
      Value('Vertex x', vx),
      Value('Vertex y', vy),
      Value('Crossings', hasRoots ? 'two' : 'none'),
    ],
  );
}