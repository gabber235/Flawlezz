import 'dart:math';

import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Pitch and frequency',
  steps: ['Note A at 440 Hz', 'One octave up'],
  inputs: [Input('hz', 'Frequency of A', 440, min: 220, max: 880, unit: 'Hz')],
  look: 'stars',
);

Scene frame(Frame f) {
  final hz = f.number('hz');
  final freq = f.step == 0 ? hz : hz * 2;
  final pitch = (log(freq / 220) / log(2) / 3).clamp(0.0, 1.0).toDouble();

  List<P> wave(double hzv) => [
        for (var i = 0; i <= 120; i++)
          P(i * 5 / 120, sin(2 * pi * hzv * (i * 5 / 120) / 1000)),
      ];

  final caption = f.step == 0
      ? '${hz.round()} Hz: the fork vibrates ${hz.round()} times each second, sending out that many pressure waves.'
      : '${(hz * 2).round()} Hz, one octave up: twice the frequency, so each wave is half as long.';

  return Scene(
    caption: caption,
    parts: [
      Diagram(things: [
        Subject('t', 'tuning-fork',
            at: P(0, 0),
            size: 3,
            label: 'Tuning fork',
            spots: [Spot('prong', label: 'Prongs')],
            params: [Param('pitch', pitch), Param('loudness', 0.6)]),
      ]),
      Chart(
        x: Axis('Time', 0, 5, unit: 'ms'),
        y: Axis('Pressure', -1, 1),
        lines: [
          Line('base', wave(hz),
              label: '${hz.round()} Hz',
              tone: f.step == 0 ? 'accent' : 'muted'),
          Line('octave', wave(hz * 2),
              label: '${(hz * 2).round()} Hz',
              tone: f.step == 1 ? 'accent' : 'muted'),
        ],
      ),
    ],
    values: [
      Value('Frequency', freq, unit: 'Hz'),
      Value('Wavelength', (343 / freq * 100).round() / 100, unit: 'm'),
      Value('Period', (1000 / freq * 100).round() / 100, unit: 'ms'),
    ],
  );
}