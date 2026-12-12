import 'dart:math';

import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Pitch and frequency',
  steps: ['A at 440 Hz', 'Octave above', 'Compare'],
  inputs: [
    Input('freq', 'Frequency of A', 440, min: 220, max: 660, unit: 'Hz'),
  ],
);

const double _x0 = 5;
const double _x1 = 155;
const double _window = 0.010; // the drawn time window is 10 ms

List<P> _wave(double hz, double amp, double cy) {
  final pts = <P>[];
  for (var x = _x0; x <= _x1; x += 1) {
    final t = (x - _x0) / (_x1 - _x0) * _window;
    pts.add(P(x, cy - amp * sin(2 * pi * hz * t)));
  }
  return pts;
}

Scene frame(Frame f) {
  final low = f.number('freq');
  final high = low * 2;
  final axis = Seg('axis', P(_x0, 50), P(_x1, 50), tone: 'muted', dashed: true);

  final values = [
    Value('Lower note', low.round(), unit: 'Hz'),
    Value('Upper note', high.round(), unit: 'Hz'),
    Value('Ratio', '2 : 1'),
  ];

  switch (f.step) {
    case 0:
      return Scene(
        caption:
            'This wave is A at the chosen frequency. Move the slider to change how many cycles fit into each second.',
        parts: [
          Sketch([
            axis,
            Poly('wave_low', _wave(low, 24, 50), tone: 'main'),
            Label('name_low', P(80, 10), 'A, ${low.round()} Hz', tone: 'main'),
          ]),
        ],
        values: values,
      );
    case 1:
      return Scene(
        caption:
            'The octave above is A at twice the frequency, so its wave repeats twice as often.',
        parts: [
          Sketch([
            axis,
            Poly('wave_high', _wave(high, 24, 50), tone: 'accent'),
            Label('name_high', P(80, 10), 'A, ${high.round()} Hz',
                tone: 'accent'),
          ]),
        ],
        values: values,
      );
    default:
      return Scene(
        caption:
            'Every second peak of the higher wave lines up with a peak of the lower one. Doubling the frequency raises the pitch by one octave.',
        parts: [
          Sketch([
            axis,
            Poly('wave_low', _wave(low, 24, 50), tone: 'main'),
            Poly('wave_high', _wave(high, 24, 50), tone: 'accent'),
            Label('name_low', P(50, 10), '${low.round()} Hz', tone: 'main'),
            Label('name_high', P(120, 10), '${high.round()} Hz',
                tone: 'accent'),
          ]),
        ],
        values: values,
      );
  }
}