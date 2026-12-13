import 'dart:math';

import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Projectile motion',
  steps: ['Aim', 'Flight', 'Landing'],
  inputs: [Input('angle', 'Launch angle', 45, min: 10, max: 80, unit: '°')],
  look: 'sky',
);

const speed = 20.0;
const g = 9.8;

Scene frame(Frame f) {
  final a = f.number('angle') * pi / 180;
  final range = speed * speed * sin(2 * a) / g;
  final peak = speed * speed * sin(a) * sin(a) / (2 * g);
  final flight = 2 * speed * sin(a) / g;

  double yAt(double x) =>
      x * tan(a) - g * x * x / (2 * speed * speed * cos(a) * cos(a));

  final path = [
    for (var i = 0; i <= 40; i++) P(range * i / 40, yAt(range * i / 40)),
  ];

  final ballX = f.step == 0 ? 0.0 : (f.step == 1 ? range * 0.5 : range);
  final ballY = f.step == 1 ? yAt(ballX) : 0.0;

  final captions = [
    'The ball leaves the ground at the launch angle, with a fixed speed.',
    'Gravity bends the path into a parabola; the ball is highest halfway.',
    'The ball lands at the same height it started, at the end of the path.',
  ];

  return Scene(
    caption: captions[f.step],
    parts: [
      Chart(
        x: Axis('Distance', 0, 50, unit: 'm'),
        y: Axis('Height', 0, 25, unit: 'm'),
        ground: true,
        lines: [
          Line('path', path,
              label: 'Path', tone: f.step == 0 ? 'muted' : 'main', dashed: f.step == 0),
        ],
        arrows: [
          if (f.step == 0)
            Arrow('v', P(0, 0), P(8 * cos(a), 8 * sin(a)), label: 'launch'),
        ],
        dots: [
          Dot('ball', P(ballX, ballY), label: 'Ball', tone: 'accent'),
          if (f.step == 2)
            Dot('land', P(range, 0), label: 'Landing point', tone: 'good'),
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