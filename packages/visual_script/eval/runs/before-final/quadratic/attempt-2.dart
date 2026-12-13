import 'package:visual/visual.dart';

const double bCoef = -4.0;
const double cCoef = 0.0;

Visual visual() => Visual(
  title: 'Parabola y = ax² - 4x',
  steps: ['Curve', 'Vertex', 'Crossings', 'Compare'],
  inputs: [Input('a', 'a', 1.0, min: 0.25, max: 2.0)],
);

// Plot mapping: x from -1 to 17, y from -18 to 8.
double px(double x) => 10.0 + (x + 1.0) * 140.0 / 18.0;
double py(double y) => 6.0 + (8.0 - y) * 3.2;

double clampY(double y) => y < -18.0 ? -18.0 : (y > 8.0 ? 8.0 : y);

P pt(double x, double y) => P(px(x), py(clampY(y)));

double yOf(double a, double x) => a * x * x + bCoef * x + cCoef;

Poly curve(String id, double a, String tone) {
  final pts = <P>[];
  for (var i = 0; i <= 72; i++) {
    final x = -1.0 + i * 18.0 / 72.0;
    pts.add(pt(x, yOf(a, x)));
  }
  return Poly(id, pts, tone: tone);
}

Scene frame(Frame f) {
  final step = f.step;
  final a = f.number('a');

  final vx = -bCoef / (2.0 * a);
  final vy = yOf(a, vx);
  final r2 = -bCoef / a; // second root; the first root is x = 0

  final captions = [
    'Changing a reshapes the parabola y = ax² - 4x. Drag the slider to try different values.',
    'The vertex is the lowest point of the curve. Its x-coordinate is -b/(2a), which equals 2/a here.',
    'The curve crosses the x-axis where y = 0, at x = 0 and at x = 4/a.',
    'Larger a makes the curve narrower. Smaller a makes it wider. Grey curves show a = 0.5 and a = 2.',
  ];

  return Scene(
    caption: captions[step],
    parts: [
      Sketch([
        Seg('xaxis', P(px(-1.0), py(0.0)), P(px(17.0), py(0.0)), tone: 'muted', arrow: true),
        Seg('yaxis', P(px(0.0), py(8.0)), P(px(0.0), py(-18.0)), tone: 'muted', arrow: true),
        Label('xname', P(152.0, 25.0), 'x'),
        Label('yname', P(22.0, 4.0), 'y'),

        if (step == 3) curve('ghost_half', 0.5, 'muted'),
        if (step == 3) curve('ghost_two', 2.0, 'muted'),
        curve('curve', a, 'main'),

        if (step >= 1) Seg('vline', pt(vx, vy), pt(vx, 0.0), tone: 'accent', dashed: true),
        if (step >= 1) Circle('vertex', pt(vx, vy), 2.5, tone: 'accent'),
        if (step >= 1)
          Label('vlabel', P(px(vx) + 16.0, py(vy)), 'Vertex', tone: 'accent'),

        if (step >= 2) Circle('root0', pt(0.0, 0.0), 2.5, tone: 'good'),
        if (step >= 2) Circle('root1', pt(r2, 0.0), 2.5, tone: 'good'),
        if (step >= 2) Label('root0name', P(px(0.0) + 12.0, py(0.0) + 9.0), 'x = 0', tone: 'good'),
        if (step >= 2)
          Label('root1name', P(px(r2), py(0.0) + 9.0), 'x = ${r2.toStringAsFixed(1)}', tone: 'good'),
      ]),
    ],
    values: [
      Value('a', a),
      Value('Vertex x', vx.toStringAsFixed(2)),
      Value('Vertex y', vy.toStringAsFixed(2)),
      Value('Roots', '0 and ${r2.toStringAsFixed(2)}'),
    ],
  );
}