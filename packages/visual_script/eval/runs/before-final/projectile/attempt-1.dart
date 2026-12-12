import 'dart:math';

import 'package:visual/visual.dart';

const double g = 9.8; // gravity, m/s^2
const double s = 12; // drawing scale, units per metre
const double speed = 10; // launch speed, m/s
const double x0 = 15; // launch x
const double y0 = 85; // launch y (ball centre, resting on ground)

Visual visual() => Visual(
  title: 'Projectile motion',
  steps: ['Aim', 'Flight', 'Landing'],
  inputs: [
    Input('angle', 'Launch angle', 45, min: 5, max: 85, unit: '°'),
  ],
);

Scene frame(Frame f) {
  final angle = f.number('angle');
  final rad = angle * pi / 180;
  final vx = speed * cos(rad);
  final vy = speed * sin(rad);

  final double flightTime = 2 * vy / g;
  final double range = vx * flightTime;
  final double maxHeight = vy * vy / (2 * g);

  // Sampled trajectory from launch to landing.
  final List<P> path = [
    for (int i = 0; i <= 30; i++)
      () {
        final t = flightTime * i / 30;
        return P(x0 + s * vx * t, y0 - s * (vy * t - 0.5 * g * t * t));
      }(),
  ];

  final double landX = x0 + s * range;
  final double apexT = vy / g;
  final double apexX = x0 + s * vx * apexT;
  final double apexY = y0 - s * maxHeight;

  final double tipX = x0 + 30 * cos(rad);
  final double tipY = y0 - 30 * sin(rad);

  final List<Shape> shapes = <Shape>[];
  shapes.add(Seg('ground', P(0, 88), P(160, 88), tone: 'muted'));

  if (f.step == 0) {
    shapes.add(Circle('ball', P(x0, y0), 3, tone: 'accent'));
    shapes.add(Seg('aim', P(x0, y0), P(tipX, tipY),
        tone: 'accent', arrow: true, grab: 'angle'));
    shapes.add(Label('angleLabel', P(tipX + 6, tipY - 4),
        '${angle.round()}°'));
    shapes.add(Label('caption', P(x0, 96), 'launch', tone: 'muted'));
  } else if (f.step == 1) {
    shapes.add(Poly('path', path, tone: 'muted'));
    shapes.add(Circle('ball', P(apexX, apexY), 3, tone: 'accent'));
    shapes.add(Seg('vx', P(apexX, apexY - 8), P(apexX + 12, apexY - 8),
        tone: 'other', arrow: true));
    shapes.add(Label('apex', P(apexX, apexY - 14), 'top of path'));
  } else {
    shapes.add(Poly('path', path, tone: 'main'));
    shapes.add(Circle('ball', P(landX, y0), 3, tone: 'good'));
    shapes.add(Label('landing', P(landX, 78), 'lands here', tone: 'good'));
  }

  final String caption = [
    'Aim the launch at the chosen angle. The ball starts from the ground.',
    'Gravity slows the upward motion. At the top, the horizontal speed remains.',
    'The ball lands back on the ground. The horizontal distance is the range.',
  ][f.step];

  return Scene(
    caption: caption,
    parts: [Sketch(shapes)],
    values: [
      Value('Range', (range * 10).round() / 10, unit: 'm'),
      Value('Max height', (maxHeight * 10).round() / 10, unit: 'm'),
      Value('Flight time', (flightTime * 10).round() / 10, unit: 's'),
    ],
  );
}