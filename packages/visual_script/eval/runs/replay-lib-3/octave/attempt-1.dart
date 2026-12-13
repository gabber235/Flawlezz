import 'dart:math';

import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Pitch and frequency',
  steps: ['A at 440 Hz', 'Octave up: 880 Hz', 'Your note'],
  inputs: [Input('freq', 'Frequency', 440, min: 220, max: 1760, unit: 'Hz')],
  look: 'stars',
);

List<P> wave(double hz) => [
      for (var i = 0; i <= 200; i++) P(i * 0.05, sin(2 * pi * hz * i * 0.05 / 1000)),
    ];

Scene frame(Frame f) {
  final freq = [440.0, 880.0, f.number('freq')][f.step];
  final pitch = ((log(freq / 220) / ln2) / 3).clamp(0.0, 1.0);
  return Scene(
    caption: [
      'The fork at 440 Hz vibrates 440 times a second, so its wave repeats about every 2.3 ms.',
      'An octave up is 880 Hz: twice the frequency, so the wave repeats twice as often and the pitch rises.',
      'Drag the slider. Higher frequency means shorter waves and a higher pitch.',
    ][f.step],
    parts: [
      Diagram(things: [
        Subject(
          't',
          'tuning-fork',
          at: P(0, 0),
          size: 3,
          label: 'Tuning fork',
          spots: [Spot('prong', label: 'Prongs', tone: 'accent')],
          params: [Param('pitch', pitch), Param('loudness', 0.6)],
        ),
      ]),
      Chart(
        x: Axis('Time', 0, 10, unit: 'ms'),
        y: Axis('Pressure', -1.2, 1.2),
        lines: [
          if (f.step > 0)
            Line('ref', wave(440), label: '440 Hz', tone: 'muted', dashed: true),
          Line('wave', wave(freq), label: '${freq.round()} Hz', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Frequency', freq.round(), unit: 'Hz'),
      Value('Wavelength', (343 / freq * 100).round() / 100, unit: 'm'),
      Value('Period', (1000 / freq * 10).round() / 10, unit: 'ms'),
    ],
  );
}