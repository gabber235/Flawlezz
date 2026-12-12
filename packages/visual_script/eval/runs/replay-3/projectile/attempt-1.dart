import 'dart:math';

import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Projectile motion',
  steps: ['Aim', 'Flight', 'Landing'],
  inputs: [Input('angle', 'Launch angle', 45, min: 10, max: 80, unit: '°')],
  look: 'field',
);

Scene frame(Frame f) {
  const speed = 20.0;
  const g = 9.8;
  final a = f.number('angle') * pi / 180;
  final vx = speed * cos(a);
  final vy = speed * sin(a);
  final flight = 2 * vy / g;
  final range = vx * flight;
  final peak = vy * vy / (2 * g);

  final path = <P>[];
  for (var i = 0; i <= 40; i++) {
    final t = flight * i / 40;
    path.add(P(vx * t, vy * t - 0.5 * g * t * t));
  }

  final ballAt = f.step == 0
      ? P(0, 0)
      : f.step == 1
          ? P(range / 2, peak)
          : P(range, 0);

  return Scene(
    caption: [
      'Choose the launch angle. The launch speed stays the same.',
      'The ball rises, slows, reaches its peak, then falls under gravity.',
      'The ball lands ${range.toStringAsFixed(1)} m from the launch point.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('Distance', 0, 45, unit: 'm'),
        y: Axis('Height', 0, 25, unit: 'm'),
        ground: true,
        lines: <Line>[
          if (f.step >= 1) Line('path', path, label: 'Path', tone: 'muted'),
        ],
        dots: <Dot>[
          Dot(
            'ball',
            ballAt,
            label: 'Ball',
            tone: f.step == 2 ? 'good' : 'accent',
          ),
        ],
        arrows: <Arrow>[
          if (f.step == 0)
            Arrow(
              'aim',
              P(0, 0),
              P(6 * cos(a), 6 * sin(a)),
              label: 'v',
              grab: 'angle',
            ),
        ],
      ),
    ],
    values: [
      Value('Range', range, unit: 'm'),
      Value('Peak height', peak, unit: 'm'),
      Value('Flight time', flight, unit: 's'),
    ],
  );
}