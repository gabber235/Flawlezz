import 'dart:math';
import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The Doppler effect',
  steps: ['Approaching', 'Close by', 'Passed'],
  inputs: [Input('speed', 'Ambulance speed', 0.4, min: 0, max: 0.8, unit: '× sound')],
  look: 'sky',
);

Scene frame(Frame f) {
  final v = f.number('speed');
  final now = [1.0, 2.5, 4.0][f.step];
  // Ambulance x position at time t (listener sits at x = 5).
  double posAt(double t) => 5 + (t - 2.5) * v * 3;
  final ambX = posAt(now);
  final lines = <Line>[];
  // One crest per emission every 0.4 s, drawn as a circle that grows with time.
  for (var k = 0; k * 0.4 <= now; k++) {
    final s = k * 0.4;
    final cx = posAt(s);
    final r = now - s;
    lines.add(Line(
      'c$k',
      [for (var i = 0; i <= 40; i++) P(cx + r * cos(i * 2 * pi / 40), 4 + r * sin(i * 2 * pi / 40))],
      tone: 'main',
    ));
  }
  final ahead = ((1 - v) * 0.4).toStringAsFixed(2);
  final behind = ((1 + v) * 0.4).toStringAsFixed(2);
  return Scene(
    caption: [
      'Each crest leaves the siren, then spreads out at the speed of sound.',
      'Crests ahead of the siren bunch together, so the pitch rises.',
      'Crests behind the siren stretch apart, so the pitch falls.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('Distance', -2, 12, unit: 'm'),
        y: Axis('Height', 0, 8),
        lines: lines,
        dots: [
          Dot('amb', P(ambX, 4), label: 'Ambulance', tone: 'accent'),
          Dot('listener', P(5, 4), label: 'Listener', tone: 'good'),
        ],
      ),
    ],
    values: [
      Value('Gap ahead', '$ahead m'),
      Value('Gap behind', '$behind m'),
      Value('Pitch heard', ambX < 5 ? 'higher' : ambX > 5 ? 'lower' : 'same'),
    ],
  );
}