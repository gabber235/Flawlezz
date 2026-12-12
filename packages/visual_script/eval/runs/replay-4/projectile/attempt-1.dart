import 'dart:math';
import 'package:visual/visual.dart';

const g = 9.8;
const v0 = 20.0;

Visual visual() => Visual(
  title: 'Projectile motion',
  steps: ['Aim', 'Flight', 'Landing'],
  inputs: [Input('angle', 'Launch angle', 45, min: 10, max: 80, unit: '°')],
  look: 'field',
);

Scene frame(Frame f) {
  final rad = f.number('angle') * pi / 180;
  final vx = v0 * cos(rad);
  final vy = v0 * sin(rad);
  final tFlight = 2 * vy / g;
  final range = vx * tFlight;
  final apex = vy * vy / (2 * g);

  final fraction = [0.0, 0.5, 1.0][f.step];
  final tNow = tFlight * fraction;
  final ballX = vx * tNow;
  final ballY = vy * tNow - 0.5 * g * tNow * tNow;

  final path = <P>[
    for (var i = 0; i <= 40; i++)
      () {
        final t = tNow * i / 40;
        return P(vx * t, vy * t - 0.5 * g * t * t);
      }(),
  ];

  final caption = [
    'Aim: the launch angle sets the direction of the launch velocity.',
    'Flight: gravity pulls the ball down while its horizontal speed stays constant.',
    'Landing: the ball returns to the ground after ${tFlight.toStringAsFixed(1)} s, '
        '${range.toStringAsFixed(1)} m from the launch point.',
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      Chart(
        x: Axis('Distance', 0, 45, unit: 'm'),
        y: Axis('Height', 0, 25, unit: 'm'),
        ground: true,
        lines: [
          if (f.step > 0) Line('path', path, label: 'Path', tone: 'muted', dashed: true),
        ],
        dots: [
          Dot('ball', P(ballX, ballY),
              label: 'Ball', tone: f.step == 2 ? 'good' : 'accent'),
        ],
        arrows: [
          if (f.step == 0)
            Arrow('v0', P(0, 0), P(vx * 0.8, vy * 0.8), label: 'v0', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Range', range, unit: 'm'),
      Value('Max height', apex, unit: 'm'),
      Value('Flight time', tFlight, unit: 's'),
    ],
  );
}