import 'dart:math';

import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Pitch and frequency',
  steps: ['A at 440 Hz', 'Octave up: 880 Hz'],
  inputs: [Input('freq', 'Base frequency', 440, min: 220, max: 880, unit: 'Hz')],
  look: 'studio',
);

Scene frame(Frame f) {
  final base = f.number('freq');
  final octave = base * 2;

  // Pressure over 0 to 10 ms, sampled every 0.05 ms.
  List<P> wave(double hz) => <P>[
    for (var i = 0; i <= 200; i++)
      P(i * 0.05, sin(2 * pi * hz * i * 0.05 / 1000)),
  ];

  final onOctave = f.step == 1;
  final shown = onOctave ? octave : base;

  return Scene(
    caption: onOctave
        ? 'An octave up doubles the frequency to ${octave.round()} Hz, so the wave repeats twice as often.'
        : 'This note is ${base.round()} Hz: the wave repeats ${base.round()} times each second.',
    parts: [
      Chart(
        x: Axis('Time', 0, 10, unit: 'ms'),
        y: Axis('Pressure', -1, 1),
        lines: [
          if (onOctave)
            Line('base', wave(base), label: '${base.round()} Hz', tone: 'muted'),
          Line(
            onOctave ? 'octave' : 'base',
            wave(shown),
            label: '${shown.round()} Hz',
            tone: 'accent',
          ),
        ],
      ),
    ],
    values: [
      Value('Frequency', shown, unit: 'Hz'),
      Value('Period', 1000 / shown, unit: 'ms'),
    ],
  );
}