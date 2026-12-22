import 'dart:math';
import 'package:visual/visual.dart';

const v0 = 20.0;
const g = 9.8;

Visual visual() => Visual(
  title: 'Projectile motion',
  steps: ['Aim', 'Flight', 'Landing'],
  inputs: [Input('angle', 'Launch angle', 45, min: 10, max: 80, unit: '°')],
  look: 'sky',
);

Scene frame(Frame f) {
  final deg = f.number('angle');
  final th = deg * pi / 180;
  final vx = v0 * cos(th);
  final vy = v0 * sin(th);
  final tFlight = 2 * vy / g;
  final range = vx * tFlight;
  final peak = vy * vy / (2 * g);

  P at(double t) => P(vx * t, vy * t - 0.5 * g * t * t);

  final path = <P>[for (var i = 0; i <= 40; i++) at(tFlight * i / 40)];
  final ball = f.step == 0
      ? P(0, 0)
      : f.step == 1
          ? at(tFlight * 0.4)
          : P(range, 0);

  return Scene(
    caption: [
      'Aim: the launch angle sets the direction of the initial velocity.',
      'Flight: gravity pulls the ball down while its horizontal speed stays constant.',
      'Landing: the ball returns to the ground after ${tFlight.toStringAsFixed(1)} s, ${range.toStringAsFixed(1)} m away.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('Distance', 0, 45, unit: 'm'),
        y: Axis('Height', 0, 25, unit: 'm'),
        ground: true,
        lines: [
          if (f.step > 0) Line('path', path, label: 'Path', tone: 'main'),
        ],
        arrows: [
          if (f.step == 0)
            Arrow('v', P(0, 0), P(vx * 0.5, vy * 0.5), label: 'v₀', tone: 'accent'),
        ],
        dots: [
          Dot('ball', ball,
              label: f.step == 2 ? 'Lands' : 'Ball',
              tone: f.step == 2 ? 'good' : 'accent'),
          if (f.step == 1) Dot('apex', at(vy / g), label: 'Peak', tone: 'muted'),
        ],
      ),
    ],
    values: [
      Value('Angle', deg, unit: '°'),
      Value('Range', range, unit: 'm'),
      Value('Peak height', peak, unit: 'm'),
      Value('Flight time', tFlight, unit: 's'),
    ],
  );
}