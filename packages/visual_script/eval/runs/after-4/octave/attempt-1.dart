import 'dart:math';

import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Pitch and frequency',
  steps: ['The note A', 'Octave above', 'Compare'],
  inputs: [
    Input('freq', 'Frequency of the lower note', 440, min: 220, max: 880, unit: 'Hz'),
  ],
);

Scene frame(Frame f) {
  final low = f.number('freq');
  final high = low * 2;

  String lowTone() => f.step == 0 ? 'accent' : (f.step == 1 ? 'muted' : 'main');
  String highTone() => f.step == 0 ? 'muted' : (f.step == 1 ? 'accent' : 'other');

  // Pressure over the first 6 ms of a pure tone at hz cycles per second.
  List<P> wave(double hz) {
    final pts = <P>[];
    for (var i = 0; i <= 120; i++) {
      final t = 6 * i / 120; // milliseconds
      pts.add(P(t, sin(2 * pi * hz * t / 1000)));
    }
    return pts;
  }

  final caption = [
    'The note A: ${low.round()} Hz, so the wave repeats ${low.round()} times each second.',
    'The octave above vibrates twice as fast, at ${high.round()} Hz.',
    'Doubling the frequency raises the pitch by one octave.',
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      Chart(
        x: Axis('Time', 0, 6, unit: 'ms'),
        y: Axis('Pressure', -1, 1),
        lines: [
          Line('low', wave(low), label: '${low.round()} Hz', tone: lowTone()),
          Line('high', wave(high), label: '${high.round()} Hz', tone: highTone()),
        ],
      ),
    ],
    values: [
      Value('Lower note', low, unit: 'Hz'),
      Value('Octave above', high, unit: 'Hz'),
      Value('Period, lower', 1000 / low, unit: 'ms'),
    ],
  );
}