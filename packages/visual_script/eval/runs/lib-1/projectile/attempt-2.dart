import 'dart:math';
import 'package:visual/visual.dart';

const speed = 20.0;
const gravity = 9.8;

Visual visual() => Visual(
  title: 'Projectile motion',
  steps: ['Aim', 'Flight', 'Landing'],
  inputs: [Input('angle', 'Launch angle', 45, min: 10, max: 80, unit: '°')],
  look: 'sky',
);

Scene frame(Frame f) {
  final th = f.number('angle') * pi / 180;
  final vx = speed * cos(th);
  final vy = speed * sin(th);
  final flight = 2 * vy / gravity;
  final range = vx * flight;
  final peak = vy * vy / (2 * gravity);

  P at(double t) => P(vx * t, vy * t - 0.5 * gravity * t * t);

  final path = <P>[for (var i = 0; i <= 40; i++) at(flight * i / 40)];
  final ballAt = [P(0, 0), at(flight / 2), P(range, 0)][f.step];

  final caption = [
    'The launch angle sets the direction of the ball’s starting velocity.',
    'Gravity pulls the ball down while its horizontal speed stays constant.',
    'The ball lands at the same height it started from, at the range shown.',
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      Chart(
        x: Axis('Distance', 0, 50, unit: 'm'),
        y: Axis('Height', 0, 22, unit: 'm'),
        ground: true,
        lines: f.step == 0
            ? <Line>[]
            : [Line('path', path, label: 'Path', tone: 'main')],
        dots: [
          Dot('ball', ballAt,
              label: f.step == 2 ? 'Lands' : 'Ball',
              tone: f.step == 2 ? 'good' : 'accent'),
        ],
        arrows: f.step == 0
            ? [Arrow('aim', P(0, 0), P(5 * cos(th), 5 * sin(th)), label: 'v0', grab: 'angle')]
            : <Arrow>[],
      ),
    ],
    values: [
      Value('Range', (range * 10).round() / 10, unit: 'm'),
      Value('Peak height', (peak * 10).round() / 10, unit: 'm'),
      Value('Flight time', (flight * 10).round() / 10, unit: 's'),
    ],
  );
}