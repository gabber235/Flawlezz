import 'dart:math';
import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The Doppler effect',
  steps: ['Approaching', 'Passing', 'Receding'],
  inputs: [Input('speed', 'Ambulance speed', 30, min: 5, max: 90, unit: '% of sound')],
  look: 'sky',
);

Scene frame(Frame f) {
  final m = f.number('speed') / 100;
  final x = [-6.0, 0.0, 6.0][f.step];
  final pitch = f.step == 0
      ? 440 / (1 - m)
      : f.step == 2
          ? 440 / (1 + m)
          : 440.0;
  final caption = [
    'The ambulance comes toward the listener. Each wave starts nearer the listener, so the waves bunch up ahead.',
    'Level with the listener, the waves are evenly spaced and the pitch heard is the true pitch.',
    'Moving away, the waves stretch out behind the ambulance, so the pitch heard drops.',
  ][f.step];

  // Each wave ring is centred where the ambulance was when it sounded.
  final rings = <Line>[
    for (var k = 1; k <= 5; k++)
      Line(
        'w$k',
        [
          for (var i = 0; i <= 40; i++)
            P(x - k * m + k * cos(2 * pi * i / 40), 4 + k * sin(2 * pi * i / 40)),
        ],
        tone: 'other',
      ),
  ];

  return Scene(
    caption: caption,
    parts: [
      Chart(
        x: Axis('Distance', -10, 10, unit: 'm'),
        y: Axis('Height', 0, 8),
        lines: [Line('road', [P(-10, 4), P(10, 4)], tone: 'muted'), ...rings],
        dots: [
          Dot('amb', P(x, 4), label: 'Ambulance', tone: 'accent'),
          Dot('ear', P(0, 1.5), label: 'Listener', tone: 'main'),
        ],
      ),
    ],
    values: [
      Value('Source pitch', 440.0, unit: 'Hz'),
      Value('Pitch heard', pitch, unit: 'Hz'),
    ],
  );
}