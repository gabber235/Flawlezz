import 'dart:math';

import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Pitch and frequency',
  steps: ['Base note', 'Octave up', 'Compare'],
  inputs: [Input('freq', 'Base frequency', 440, min: 220, max: 660, unit: 'Hz')],
);

// Draws a sine wave over a fixed 10 ms window, so higher frequencies show more cycles.
List<P> wave(double freq, double cy, double amp) => <P>[
  for (var i = 0; i <= 70; i++)
    P(10 + i * 2.0, cy - amp * sin(2 * pi * freq * (i * 2.0 / 140) * 0.01)),
];

Scene frame(Frame f) {
  final freq = f.number('freq');
  final octave = freq * 2;
  final knobX = 10 + (freq - 220) / (660 - 220) * 140;
  final cycles = (freq * 0.01 * 10).round() / 10;

  final captions = [
    'A sound wave at the base frequency. Its pitch depends on how many cycles pass each second.',
    'The octave up has twice the frequency, so its wave repeats twice as often.',
    'Both waves cover the same 10 ms. For each cycle of the lower note, the higher note completes two.',
  ];

  return Scene(
    caption: captions[f.step],
    parts: [
      Sketch([
        Seg('track', P(10, 90), P(150, 90), tone: 'muted'),
        Circle('knob', P(knobX, 90), 3, tone: 'accent', grab: 'freq'),
        Label('knobLbl', P(80, 83), 'drag to change pitch'),
        Poly('base', wave(freq, 30, 9), tone: 'main'),
        Label('baseLbl', P(80, 14), 'Base ${freq.round()} Hz', tone: 'main'),
        if (f.step >= 1) ...[
          Poly('octave', wave(octave, 66, 9), tone: 'other'),
          Label('octLbl', P(80, 50), 'Octave ${octave.round()} Hz', tone: 'other'),
        ],
      ]),
    ],
    values: [
      Value('Base', freq.round(), unit: 'Hz'),
      Value('Octave', octave.round(), unit: 'Hz'),
      Value('Base cycles in 10 ms', cycles, unit: 'cycles'),
    ],
  );
}