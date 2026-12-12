import 'dart:math';

import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Pitch and frequency',
  steps: ['A440', 'Change the note', 'The octave'],
  inputs: [
    Input('freq', 'Frequency of second note', 880, min: 220, max: 1760, unit: 'Hz'),
  ],
);

List<P> wave(double hz) {
  final pts = <P>[];
  for (var i = 0; i <= 120; i++) {
    final t = 10 * i / 120; // milliseconds
    pts.add(P(t, sin(2 * pi * hz * t / 1000)));
  }
  return pts;
}

Scene frame(Frame f) {
  final hz = f.number('freq');
  final ratio = hz / 440;

  final lines = <Line>[];
  if (f.step != 1) {
    lines.add(Line('a440', wave(440),
        label: 'A440', tone: f.step == 0 ? 'accent' : 'main'));
  }
  if (f.step != 0) {
    lines.add(Line('second', wave(hz),
        label: '${hz.round()} Hz', tone: f.step == 1 ? 'accent' : 'other'));
  }

  final caption = [
    'A440 vibrates 440 times each second. Its wave shows 4.4 cycles in 10 ms.',
    'Raising the frequency packs more cycles into the same time, so the pitch rises.',
    'Doubling 440 Hz gives 880 Hz, the A one octave higher. An octave is a ratio of 2.',
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      Chart(
        x: Axis('Time', 0, 10, unit: 'ms'),
        y: Axis('Pressure', -1.2, 1.2),
        lines: lines,
      ),
    ],
    values: [
      Value('Second note', hz, unit: 'Hz'),
      Value('Ratio to A440', ratio, unit: 'x'),
    ],
  );
}