import 'dart:math';
import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Projectile motion',
  steps: ['Aim', 'Flight', 'Landing'],
  inputs: [Input('angle', 'Launch angle', 45, min: 10, max: 80, unit: '°')],
  look: 'sky',
);

Scene frame(Frame f) {
  const v = 10.0, g = 10.0;
  final th = f.number('angle') * pi / 180;
  final vx = v * cos(th), vy = v * sin(th);
  final tf = 2 * vy / g;
  final range = vx * tf;
  final peak = vy * vy / (2 * g);

  P pt(double t) => P(vx * t, vy * t - 0.5 * g * t * t);

  final path = [for (var i = 0; i <= 40; i++) pt(tf * i / 40)];
  final ball = f.step == 0
      ? pt(0)
      : f.step == 1
          ? pt(tf / 2)
          : P(range, 0);

  return Scene(
    caption: [
      'Aim: the launch angle sets the direction of the launch speed.',
      'Flight: gravity pulls the ball down, so it follows a curved path.',
      'Landing: the ball returns to the ground after a horizontal distance called the range.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('Distance', 0, 12, unit: 'm'),
        y: Axis('Height', 0, 7, unit: 'm'),
        ground: true,
        lines: [
          if (f.step >= 1) Line('path', path, label: 'Path', tone: 'main'),
        ],
        arrows: [
          if (f.step == 0) Arrow('vel', P(0, 0), P(vx * 0.3, vy * 0.3), label: 'v'),
        ],
        dots: [
          Dot('ball', ball, label: 'Ball', tone: f.step == 2 ? 'good' : 'accent'),
        ],
      ),
    ],
    values: [
      Value('Range', '${range.toStringAsFixed(1)} m'),
      Value('Peak height', '${peak.toStringAsFixed(1)} m'),
    ],
  );
}