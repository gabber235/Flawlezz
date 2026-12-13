import 'dart:math';
import 'package:visual/visual.dart';

const speed = 14.0;
const g = 9.8;

Visual visual() => Visual(
  title: 'Projectile motion',
  steps: ['Aim', 'Flight', 'Landing'],
  inputs: [Input('angle', 'Launch angle', 45, min: 10, max: 80, unit: '°')],
  look: 'sky',
);

Scene frame(Frame f) {
  final angle = f.number('angle');
  final rad = angle * pi / 180;
  final vx = speed * cos(rad);
  final vy = speed * sin(rad);
  final flight = 2 * vy / g;
  final range = vx * flight;
  final t = [0.0, flight / 2, flight][f.step];

  P at(double s) => P(vx * s, vy * s - g * s * s / 2);

  return Scene(
    caption: [
      'Aim the launch at ${angle.round()} degrees. The angle and speed set the path.',
      'Gravity pulls the ball down while its sideways speed stays constant.',
      'The ball lands ${range.toStringAsFixed(1)} m away, where its height returns to zero.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('Distance', 0, 25, unit: 'm'),
        y: Axis('Height', 0, 12, unit: 'm'),
        ground: true,
        lines: [
          if (f.step > 0)
            Line('path', [for (var i = 0; i <= 40; i++) at(t * i / 40)],
                label: 'Path', tone: 'main'),
        ],
        arrows: [
          if (f.step == 0)
            Arrow('v0', P(0, 0), P(vx * 0.5, vy * 0.5), label: 'Launch speed'),
        ],
        dots: [
          Dot('ball', at(t), label: 'Ball', tone: 'accent'),
          if (f.step == 2)
            Dot('land', P(range, 0), label: 'Landing', tone: 'good'),
        ],
      ),
    ],
    values: [
      Value('Angle', angle, unit: '°'),
      Value('Flight time', flight, unit: 's'),
      if (f.step == 2) Value('Range', range, unit: 'm'),
    ],
  );
}