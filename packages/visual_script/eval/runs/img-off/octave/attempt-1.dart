import 'dart:math';

import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Pitch and frequency',
  steps: ['The note A', 'A one octave up', 'Change the pitch'],
  inputs: [Input('freq', 'Lower A frequency', 440, min: 220, max: 880, unit: 'Hz')],
  look: 'stars',
);

// Each octave doubles the frequency, so pitch rises by one unit per octave.
double pitchOf(double hz) => (log(hz / 220) / ln2 / 3).clamp(0.0, 1.0);

Scene frame(Frame f) {
  final lo = f.number('freq');
  final hi = lo * 2;
  final step = f.step;

  // Sine wave over 4 ms: higher frequency means more cycles in the same window.
  List<P> wave(double hz) => [
        for (var i = 0; i <= 200; i++) P(i / 50, sin(pi * hz * (i / 50) / 220) * 0.9),
      ];

  return Scene(
    caption: [
      'A at 440 Hz vibrates 440 times each second.',
      'Doubling the frequency to 880 Hz gives the A one octave higher.',
      'Drag the slider: the higher A always sits at twice the frequency.',
    ][step],
    parts: [
      Diagram(things: [
        Subject('lo', 'tuning-fork', at: P(0, 0), size: 2.6,
            tone: step == 0 ? 'accent' : 'main',
            spots: [Spot('prong', label: 'A ${lo.round()} Hz')],
            params: [Param('pitch', pitchOf(lo))]),
        Subject('hi', 'tuning-fork', at: P(4.2, 0), size: 2.6,
            tone: step == 1 ? 'accent' : 'main',
            spots: [Spot('prong', label: 'A ${hi.round()} Hz')],
            params: [Param('pitch', pitchOf(hi))]),
      ]),
      Chart(
        x: Axis('Time', 0, 4, unit: 'ms'),
        y: Axis('Pressure', -1.2, 1.2),
        lines: [
          Line('w1', wave(lo), label: 'A ${lo.round()} Hz', tone: step == 0 ? 'accent' : 'main'),
          Line('w2', wave(hi), label: 'A ${hi.round()} Hz', tone: step == 1 ? 'accent' : 'other'),
        ],
      ),
    ],
    values: [
      Value('Lower A', lo, unit: 'Hz'),
      Value('Higher A', hi, unit: 'Hz'),
      Value('Ratio', '2 : 1'),
    ],
  );
}