import 'dart:math';

import 'package:visual/visual.dart';

const v0 = 20.0; // launch speed, m/s
const g = 9.8; // gravity, m/s^2

Visual visual() => Visual(
  title: 'Projectile motion',
  steps: ['Aim', 'Flight', 'Landing'],
  inputs: [Input('angle', 'Launch angle', 45, min: 10, max: 80, unit: '°')],
  look: 'sky',
);

Scene frame(Frame f) {
  final rad = f.number('angle') * pi / 180;
  final vx = v0 * cos(rad);
  final vy = v0 * sin(rad);
  final tFlight = 2 * vy / g;
  final range = vx * tFlight;
  final peak = vy * vy / (2 * g);

  final tNow = [0.0, tFlight / 2, tFlight][f.step];
  final pos = P(vx * tNow, vy * tNow - 0.5 * g * tNow * tNow);

  final path = List<P>.generate(41, (i) {
    final t = tFlight * i / 40;
    return P(vx * t, vy * t - 0.5 * g * t * t);
  });

  return Scene(
    caption: [
      'Aim: the launch angle sets the direction of the initial velocity.',
      'Flight: gravity pulls the ball down, so it follows a curved path.',
      'Landing: the ball returns to the ground at the range.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('Distance', 0, 45, unit: 'm'),
        y: Axis('Height', 0, 25, unit: 'm'),
        lines: [
          Line('path', path, label: 'Path', tone: f.step == 0 ? 'muted' : 'main'),
        ],
        dots: [
          Dot('ball', pos, label: 'Ball', tone: f.step == 2 ? 'good' : 'accent'),
        ],
        arrows: [
          if (f.step == 0) Arrow('aim', P(0, 0), P(vx * 0.6, vy * 0.6), label: 'v0'),
        ],
        ground: true,
      ),
    ],
    values: [
      Value('Range', range, unit: 'm'),
      Value('Peak height', peak, unit: 'm'),
      Value('Flight time', tFlight, unit: 's'),
    ],
  );
}