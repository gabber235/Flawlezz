import 'dart:math';

import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Projectile motion',
  steps: ['Aim', 'Flight', 'Landing'],
  inputs: [Input('angle', 'Launch angle', 45, min: 10, max: 80, unit: '°')],
  look: 'field',
);

Scene frame(Frame f) {
  const v = 20.0, g = 9.8;
  final a = f.number('angle') * pi / 180;
  final vx = v * cos(a), vy = v * sin(a);
  final flight = 2 * vy / g;
  final range = vx * flight;
  final tNow = f.step == 0 ? 0.0 : (f.step == 1 ? flight / 2 : flight);
  final tEnd = f.step == 1 ? flight / 2 : flight;
  final bx = vx * tNow;
  final by = max(0.0, vy * tNow - 0.5 * g * tNow * tNow);

  final path = <P>[
    for (var i = 0; i <= 40; i++)
      P(vx * tEnd * i / 40,
          max(0.0, vy * tEnd * i / 40 - 0.5 * g * pow(tEnd * i / 40, 2))),
  ];

  return Scene(
    caption: [
      'Aim: the launch angle sets the direction of the initial velocity.',
      'Flight: gravity pulls the ball down while it keeps moving sideways.',
      'Landing: the ball returns to the ground after ${flight.toStringAsFixed(1)} s, ${range.toStringAsFixed(1)} m away.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('Distance', 0, 50, unit: 'm'),
        y: Axis('Height', 0, 30, unit: 'm'),
        lines: [
          if (f.step > 0) Line('path', path, label: 'Path', tone: 'main'),
        ],
        dots: [
          Dot('ball', P(bx, by), label: 'Ball',
              tone: f.step == 2 ? 'good' : 'accent'),
        ],
        arrows: [
          if (f.step == 0)
            Arrow('aim', P(0, 0), P(8 * cos(a), 8 * sin(a)),
                label: 'v0', tone: 'accent'),
        ],
        ground: true,
      ),
    ],
    values: [
      Value('Time', tNow, unit: 's'),
      Value('Height', by, unit: 'm'),
      Value('Distance', bx, unit: 'm'),
    ],
  );
}