import 'dart:math';
import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'How the eye focuses',
  steps: ['Far object', 'Near object', 'Lens thickens'],
  inputs: [Input('dist', 'Object distance', 3, min: 1, max: 4, unit: 'm')],
  look: 'body',
);

Scene frame(Frame f) {
  final lensX = 5.0;
  final axisY = 2.0;
  final retinaX = 7.0;
  final h = 0.8;
  final d = 2.0;
  final dist = f.number('dist');
  final ox = lensX - dist;
  final fl = 1 / (1 / dist + 1 / d);
  final thick = 0.5 / fl;
  final imgY = axisY - h * d / dist;
  double r(double x) => (x * 100).round() / 100;

  final pts = <P>[];
  for (var i = 0; i <= 40; i++) {
    final u = -1 + 2 * i / 40;
    pts.add(P(lensX + u * thick / 2, axisY + 1.2 * sqrt(1 - u * u)));
  }
  for (var i = 40; i >= 0; i--) {
    final u = -1 + 2 * i / 40;
    pts.add(P(lensX + u * thick / 2, axisY - 1.2 * sqrt(1 - u * u)));
  }

  return Scene(
    caption: [
      'A distant object sends nearly parallel rays, so the lens needs little bending.',
      'A near object sends diverging rays, so the lens must bend them more.',
      'The lens thickens and shortens its focal length, so the rays meet on the retina.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('Position', 0, 8),
        y: Axis('Height', 0, 4),
        lines: [
          Line('axis', [P(0, axisY), P(8, axisY)], tone: 'muted'),
          Line('lens', pts, label: 'Lens', tone: f.step == 2 ? 'accent' : 'main', fill: true),
          Line('ray1', [P(ox, axisY + h), P(lensX, axisY + h), P(retinaX, imgY)], label: 'Ray', tone: 'other'),
          Line('ray2', [P(ox, axisY + h), P(retinaX, imgY)], label: 'Ray', tone: 'other'),
          Line('ret', [P(retinaX, 0.4), P(retinaX, 3.6)], label: 'Retina', tone: 'good'),
        ],
        dots: [
          Dot('obj', P(ox, axisY + h), label: 'Object', tone: 'accent', grab: 'dist'),
          Dot('img', P(retinaX, imgY), label: 'Image', tone: 'good'),
        ],
      ),
    ],
    values: [
      Value('Object distance', r(dist), unit: 'm'),
      Value('Focal length', r(fl), unit: 'm'),
      Value('Lens thickness', r(thick)),
    ],
  );
}