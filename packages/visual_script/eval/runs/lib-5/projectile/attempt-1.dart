import 'dart:math';

import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Projectile motion',
  steps: ['Aim', 'Flight', 'Landing'],
  inputs: [Input('angle', 'Launch angle', 45, min: 10, max: 80, unit: '°')],
  look: 'sky',
);

Scene frame(Frame f) {
  const v = 20.0;
  const g = 9.8;
  final a = f.number('angle') * pi / 180;
  final vx = v * cos(a);
  final vy = v * sin(a);
  final flightTime = 2 * vy / g;
  final range = vx * flightTime;
  final height = vy * vy / (2 * g);

  final frac = [0.0, 0.5, 1.0][f.step];
  final tNow = flightTime * frac;

  P pointAt(double t) => P(vx * t, vy * t - 0.5 * g * t * t);

  final solid = <P>[for (var i = 0; i <= 40; i++) pointAt(tNow * i / 40)];
  final preview = <P>[for (var i = 0; i <= 40; i++) pointAt(flightTime * i / 40)];
  final ball = pointAt(tNow);

  return Scene(
    caption: [
      'Aim the launch angle. The ball leaves the ground with a speed of 20 m/s.',
      'Gravity pulls the ball down while its sideways speed stays the same.',
      'The ball lands at the same height it started from, at the range shown.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('Distance', 0, 45, unit: 'm'),
        y: Axis('Height', 0, 25, unit: 'm'),
        ground: true,
        lines: [
          Line('preview', preview, label: 'Full path', tone: 'muted', dashed: true),
          Line('path', solid, label: 'Path', tone: 'main'),
        ],
        dots: [
          Dot('ball', ball,
              label: ['Ball', 'Ball', 'Lands'][f.step],
              tone: f.step == 2 ? 'good' : 'accent'),
        ],
        arrows: [
          if (f.step == 0)
            Arrow('v', P(0, 0), P(vx * 0.6, vy * 0.6), label: 'v'),
        ],
      ),
    ],
    values: [
      Value('Range', range.round(), unit: 'm'),
      Value('Max height', height.round(), unit: 'm'),
      Value('Flight time', (flightTime * 10).round() / 10, unit: 's'),
    ],
  );
}