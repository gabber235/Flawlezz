import 'package:visual/visual.dart';
import 'dart:math' as m;

const double speed = 20.0; // launch speed in m/s
const double g = 9.8; // gravity in m/s²

Visual visual() => Visual(
  title: 'Projectile motion',
  steps: ['Aim', 'Flight', 'Landing'],
  inputs: [Input('angle', 'Launch angle', 45, min: 10, max: 80, unit: '°')],
  look: 'field',
);

double r1(double x) => (x * 10).round() / 10;

List<P> arc(double vx, double vy, double t0, double t1) {
  final pts = <P>[];
  for (var i = 0; i <= 40; i++) {
    final t = t0 + (t1 - t0) * i / 40;
    pts.add(P(vx * t, vy * t - 0.5 * g * t * t));
  }
  return pts;
}

Scene frame(Frame f) {
  final deg = f.number('angle');
  final rad = deg * m.pi / 180;
  final vx = speed * m.cos(rad);
  final vy = speed * m.sin(rad);
  final tApex = vy / g;
  final tFlight = 2 * vy / g;
  final range = vx * tFlight;
  final height = vy * vy / (2 * g);
  final apexX = vx * tApex;
  final s = f.step;

  final ball = s == 0
      ? P(0, 0)
      : s == 1
          ? P(apexX, height)
          : P(range, 0);

  final caption = [
    'Aim: the launch angle sets the direction of the velocity. Drag the arrow to change it.',
    'In flight only gravity acts. Horizontal speed stays the same while vertical speed drops to zero at the top.',
    'The ball lands back at launch height after ${r1(range)} m.',
  ][s];

  final values = s == 0
      ? [
          Value('Angle', deg, unit: '°'),
          Value('Vx', r1(vx), unit: 'm/s'),
          Value('Vy', r1(vy), unit: 'm/s'),
        ]
      : s == 1
          ? [
              Value('Top height', r1(height), unit: 'm'),
              Value('Time to top', r1(tApex), unit: 's'),
              Value('Vy at top', 0, unit: 'm/s'),
            ]
          : [
              Value('Range', r1(range), unit: 'm'),
              Value('Flight time', r1(tFlight), unit: 's'),
            ];

  return Scene(
    caption: caption,
    parts: [
      Chart(
        x: Axis('Distance', 0, 45, unit: 'm'),
        y: Axis('Height', 0, 25, unit: 'm'),
        ground: true,
        lines: [
          if (s >= 1)
            Line('rise', arc(vx, vy, 0, tApex),
                label: 'Rise', tone: 'main'),
          if (s == 1)
            Line('fall', arc(vx, vy, tApex, tFlight),
                label: 'Fall', tone: 'muted', dashed: true),
          if (s == 2)
            Line('fall', arc(vx, vy, tApex, tFlight),
                label: 'Fall', tone: 'main'),
        ],
        dots: [
          // At launch the aim arrow already starts here, so the dot stays unlabeled.
          Dot('ball', ball,
              label: s == 0 ? '' : ['', 'Top', 'Lands'][s],
              tone: s == 2 ? 'good' : 'main'),
        ],
        arrows: [
          Arrow('aim', P(0, 0), P(0.5 * vx, 0.5 * vy),
              label: 'v',
              tone: s == 0 ? 'accent' : 'muted',
              grab: 'angle'),
          if (s == 1)
            Arrow('vx', P(apexX, height), P(apexX + 0.4 * vx, height),
                label: 'vx', tone: 'other'),
        ],
      ),
    ],
    values: values,
  );
}