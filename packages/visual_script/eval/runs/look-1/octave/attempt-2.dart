import 'dart:math';

import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Pitch and frequency',
  steps: ['A440', 'A880, an octave up', 'Your frequency'],
  inputs: [Input('freq', 'Frequency', 440, min: 110, max: 1760, unit: 'Hz')],
  look: 'stars',
);

// Pressure over 10 ms for a tone of [hz] cycles per second.
List<P> wave(double hz) => [
  for (var i = 0; i <= 160; i++)
    P(i / 16, sin(2 * pi * hz * i / 16000)),
];

Scene frame(Frame f) {
  final hz = f.number('freq');
  final shown = [440.0, 880.0, hz][f.step];
  final captions = [
    'The note A at 440 Hz: the air pressure rises and falls 440 times each second.',
    'Doubling the frequency to 880 Hz gives the A one octave higher. The wave has twice as many cycles in the same time.',
    'Drag the frequency. More cycles per second means a higher pitch.',
  ];
  // Only two lines at any time. The second line keeps the same id in every
  // step, so it glides from 880 Hz to the learner's frequency instead of
  // being removed and added, and only one short label is shown beside it.
  return Scene(
    caption: captions[f.step],
    parts: [
      Chart(
        x: Axis('Time', 0, 10, unit: 'ms'),
        y: Axis('Pressure', -1.3, 1.3),
        lines: [
          Line('a440', wave(440),
              label: f.step == 0 ? 'A 440 Hz' : '',
              tone: f.step == 0 ? 'accent' : 'muted'),
          if (f.step == 0)
            Line('second', wave(880), label: '', tone: 'muted')
          else
            Line('second', wave(f.step == 1 ? 880 : hz),
                label: f.step == 1 ? '880 Hz' : '${hz.round()} Hz',
                tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Frequency', shown, unit: 'Hz'),
      Value('Octaves above A440', log(shown / 440) / ln2),
    ],
  );
}