import 'dart:math';

import 'package:visual/visual.dart';

const double g = 9.8;
const double speed = 10;
const double x0 = 15;
const double groundY = 90;
const double ballR = 3;
const double scale = 12;

double radians(double deg) => deg * pi / 180;

double flightTime(double deg) => 2 * speed * sin(radians(deg)) / g;

double rangeMetres(double deg) => speed * speed * sin(2 * radians(deg)) / g;

double maxHeightMetres(double deg) {
  final s = speed * sin(radians(deg));
  return s * s / (2 * g);
}

P pathPoint(double deg, double t) {
  final th = radians(deg);
  final x = x0 + scale * speed * cos(th) * t;
  final h = speed * sin(th) * t - 0.5 * g * t * t;
  return P(x, groundY - ballR - scale * h);
}

Visual visual() => Visual(
  title: 'Projectile motion',
  steps: ['Aim', 'Flight', 'Landing'],
  inputs: [
    Input('angle', 'Launch angle', 45, min: 10, max: 80, unit: '°'),
  ],
);

Scene frame(Frame f) {
  final deg = f.number('angle');
  final flight = flightTime(deg);
  final progress = [0.0, 0.5, 1.0][f.step];
  final th = radians(deg);
  final launch = P(x0, groundY - ballR);
  final tip = P(x0 + 28 * cos(th), groundY - ballR - 28 * sin(th));
  final ball = pathPoint(deg, flight * progress);
  final landing = P(x0 + scale * speed * cos(th) * flight, groundY);

  final captions = [
    'Pick a launch angle. The ball leaves the ground at this angle, with the same starting speed every time.',
    'In flight, gravity slows the upward motion and pulls the ball down, while its horizontal speed stays the same. The path is a parabola.',
    'The ball lands back at ground level. Its horizontal distance from the launch point is the range.',
  ];

  return Scene(
    caption: captions[f.step],
    parts: [
      Sketch([
        Seg('ground', P(0, groundY), P(160, groundY), tone: 'muted'),
        if (f.step == 0)
          Poly(
            'preview',
            [for (var i = 0; i <= 40; i++) pathPoint(deg, flight * i / 40)],
            tone: 'muted',
          ),
        if (f.step == 0)
          Seg('aim', launch, tip, tone: 'accent', arrow: true),
        if (f.step == 0)
          Circle('handle', tip, 3, tone: 'accent', grab: 'angle'),
        if (f.step == 0)
          Label('angleLabel', P(x0 + 40, groundY - 12), '${deg.round()}°', tone: 'accent'),
        if (progress > 0)
          Poly(
            'path',
            [
              for (var i = 0; i <= 40; i++)
                pathPoint(deg, flight * progress * i / 40),
            ],
            tone: 'main',
          ),
        if (f.step == 2)
          Circle('landing', P(landing.x, groundY), 2, tone: 'good', fill: true),
        Circle('ball', ball, ballR, tone: 'accent', fill: true),
      ]),
    ],
    values: [
      Value('Angle', deg.round(), unit: '°'),
      Value('Flight time', (flight * 100).round() / 100, unit: 's'),
      Value('Max height', (maxHeightMetres(deg) * 100).round() / 100, unit: 'm'),
      Value('Range', (rangeMetres(deg) * 100).round() / 100, unit: 'm'),
    ],
  );
}