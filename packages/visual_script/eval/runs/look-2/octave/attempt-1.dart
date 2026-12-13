import 'dart:math';
import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Pitch and frequency',
  steps: ['A440', 'A880: one octave up', 'Your frequency'],
  inputs: [Input('freq', 'Frequency', 440, min: 110, max: 1000, unit: 'Hz')],
  look: 'studio',
);

List<P> wave(double hz) => <P>[
  for (var i = 0; i <= 200; i++)
    P(i * 0.05, 0.9 * sin(2 * pi * hz * i * 0.05 / 1000)),
];

Scene frame(Frame f) {
  final user = f.number('freq');
  final captions = [
    'A440 vibrates 440 times per second. It is the standard reference A.',
    'A880 vibrates twice as fast. Doubling the frequency raises the pitch by one octave.',
    'Drag the frequency slider. Higher frequency means more cycles per second and a higher pitch.',
  ];
  return Scene(
    caption: captions[f.step],
    parts: [
      Chart(
        x: Axis('Time', 0, 10, unit: 'ms'),
        y: Axis('Pressure', -1, 1),
        lines: [
          Line('a440', wave(440), label: 'A440',
              tone: f.step == 0 ? 'accent' : 'main'),
          Line('a880', wave(880), label: 'A880',
              tone: f.step == 1 ? 'accent' : 'other'),
          Line('yours', wave(user), label: 'Yours',
              tone: f.step == 2 ? 'accent' : 'muted'),
        ],
      ),
    ],
    values: [
      Value('Frequency', user, unit: 'Hz'),
      Value('Period', 1000 / user, unit: 'ms'),
    ],
  );
}