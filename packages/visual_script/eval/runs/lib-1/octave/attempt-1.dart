import 'dart:math';
import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Pitch and frequency',
  steps: ['One A', 'The A above', 'Compare'],
  inputs: [Input('freq', 'Low A frequency', 440, min: 220, max: 660, unit: 'Hz')],
  look: 'stars',
);

List<P> wave(double hz) {
  final pts = <P>[];
  for (var i = 0; i <= 120; i++) {
    final t = 20.0 * i / 120; // milliseconds
    pts.add(P(t, sin(2 * pi * hz * t / 1000)));
  }
  return pts;
}

Chart waveChart(String id, double hz, String label, String tone) => Chart(
  x: Axis('Time', 0, 20, unit: 'ms'),
  y: Axis('Pressure', -1.2, 1.2),
  lines: [Line(id, wave(hz), label: label, tone: tone)],
);

Scene frame(Frame f) {
  final low = f.number('freq');
  final high = low * 2;
  final caption = [
    'An A at 440 Hz makes the air vibrate 440 times each second.',
    'The A an octave up vibrates at 880 Hz, twice as fast.',
    'Drag the frequency: the octave above always vibrates at twice the rate.',
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      if (f.step != 1) waveChart('a440', low, '${low.round()} Hz', f.step == 0 ? 'accent' : 'main'),
      if (f.step != 0) waveChart('a880', high, '${high.round()} Hz', 'accent'),
    ],
    values: [
      Value('Frequency', f.step == 1 ? high : low, unit: 'Hz'),
      Value('Period', 1000 / (f.step == 1 ? high : low), unit: 'ms'),
      if (f.step == 2) Value('Ratio', '2 to 1'),
    ],
  );
}