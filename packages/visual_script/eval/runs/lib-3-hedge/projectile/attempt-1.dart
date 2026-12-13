import 'dart:math';
import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Projectile motion',
  steps: ['Aim', 'Flight', 'Landing'],
  inputs: [Input('angle', 'Launch angle', 45, min: 10, max: 80, unit: '°')],
  look: 'sky',
);

Scene frame(Frame f) {
  const v = 20.0, g = 9.8;
  final theta = f.number('angle') * pi / 180;
  final vx = v * cos(theta), vy = v * sin(theta);
  final tFlight = 2 * vy / g;
  final range = vx * tFlight;
  final hMax = vy * vy / (2 * g);

  final path = List.generate(41, (i) {
    final t = tFlight * i / 40;
    return P(vx * t, vy * t - g * t * t / 2);
  });

  final ball = <P>[P(0, 0), P(range / 2, hMax), P(range, 0)][f.step];

  return Scene(
    caption: [
      'Aim: the launch angle sets the direction the ball leaves the ground.',
      'Flight: gravity pulls the ball down while its sideways speed stays constant. It peaks halfway through.',
      'Landing: the ball returns to the ground. The horizontal distance covered is the range.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('Distance', 0, 45, unit: 'm'),
        y: Axis('Height', 0, 25, unit: 'm'),
        lines: [
          if (f.step >= 1) Line('path', path, label: 'Path', tone: 'main', dashed: true),
        ],
        dots: [
          Dot('ball', ball, label: 'Ball', tone: f.step == 2 ? 'good' : 'accent'),
        ],
        arrows: [
          if (f.step == 0)
            Arrow('aim', P(0, 0), P(4 * cos(theta), 4 * sin(theta)), label: 'v', grab: 'angle'),
        ],
        ground: true,
      ),
    ],
    values: [
      Value('Range', range, unit: 'm'),
      Value('Peak height', hMax, unit: 'm'),
      Value('Flight time', tFlight, unit: 's'),
    ],
  );
}