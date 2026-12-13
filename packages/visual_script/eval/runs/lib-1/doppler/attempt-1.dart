import 'dart:math';
import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The Doppler effect',
  steps: ['Approaching', 'Passing', 'Receding'],
  inputs: [Input('speed', 'Ambulance speed', 0.4, min: 0.1, max: 0.9)],
  look: 'sky',
);

Scene frame(Frame f) {
  const c = 1.2; // speed of sound in scene units
  final s = f.number('speed'); // fraction of the speed of sound
  final v = s * c;
  final sx = [-3.0, 0.0, 3.0][f.step];
  final hz = f.step == 0 ? 440 / (1 - s) : f.step == 1 ? 440.0 : 440 / (1 + s);

  // Each ring is a sound crest emitted earlier, from where the ambulance was then.
  final lines = <Line>[];
  for (var i = 1; i <= 7; i++) {
    final age = i * 0.5;
    final cx = sx - v * age;
    final r = c * age;
    final pts = <P>[
      for (var k = 0; k <= 48; k++)
        P(cx + r * cos(2 * pi * k / 48), r * sin(2 * pi * k / 48)),
    ];
    lines.add(Line('ring$i', pts, label: '', tone: age < 1 ? 'accent' : 'main'));
  }

  return Scene(
    caption: [
      'The ambulance approaches: the crests bunch up ahead of it, so the pitch rises.',
      'Level with you, the pitch is the true 440 Hz.',
      'It recedes: the crests spread out behind, so the pitch falls.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('Across', -7, 7, unit: 'm'),
        y: Axis('Depth', -5, 5),
        lines: lines,
        dots: [
          Dot('amb', P(sx, 0), label: 'Ambulance', tone: 'accent'),
          Dot('ear', P(0, 0), label: 'Listener', tone: 'other'),
        ],
        arrows: [
          Arrow('dir', P(sx - 0.6, -1.8), P(sx + 0.6, -1.8), label: 'motion'),
        ],
      ),
    ],
    values: [
      Value('Heard pitch', hz.round(), unit: 'Hz'),
      Value('Speed', (s * 100).round(), unit: '% of sound'),
    ],
  );
}