import 'dart:math';

import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Pitch and frequency',
  steps: ['One note', 'Octave higher', 'Lining up'],
  inputs: [
    Input('freq', 'Low note frequency', 440, min: 220, max: 880, unit: 'Hz'),
  ],
  look: 'studio',
);

Scene frame(Frame f) {
  final base = f.number('freq');
  final high = base * 2;
  const windowMs = 5.0;
  const n = 240;

  // Pressure over time (x in ms) for a sine wave of frequency hz.
  List<P> wave(double hz) => [
    for (var i = 0; i <= n; i++)
      P(
        windowMs * i / n,
        sin(2 * pi * hz * windowMs * i / n / 1000),
      ),
  ];

  final captions = [
    'A note at ${base.round()} Hz: the wave repeats ${base.round()} times each second.',
    'Doubling the frequency gives ${high.round()} Hz, the same note an octave higher.',
    'Both waves start together at every cycle of the low note; the high note fits two cycles into that time.',
  ];

  return Scene(
    caption: captions[f.step],
    parts: [
      Chart(
        x: Axis('Time', 0, windowMs, unit: 'ms'),
        y: Axis('Pressure', -1.2, 1.2),
        lines: [
          Line('low', wave(base), label: 'Low note', tone: 'main'),
          if (f.step > 0)
            Line('high', wave(high), label: 'High note', tone: 'accent'),
        ],
        dots: f.step == 2
            ? [
                for (var k = 0; k * 1000 / base <= windowMs; k++)
                  Dot(
                    'sync$k',
                    P(k * 1000 / base, 0),
                    label: k == 0 ? 'In phase' : '',
                    tone: 'good',
                  ),
              ]
            : [],
      ),
    ],
    values: [
      Value('Low note', base.round(), unit: 'Hz'),
      Value('High note', high.round(), unit: 'Hz'),
      Value('Low period', '${(1000 / base).toStringAsFixed(2)} ms'),
    ],
  );
}