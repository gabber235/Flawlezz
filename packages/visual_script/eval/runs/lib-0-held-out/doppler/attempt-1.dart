import 'dart:math';
import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The Doppler effect',
  steps: ['Ambulance coming', 'Getting closer', 'Passing the listener', 'Moving away'],
  inputs: [Input('speed', 'Ambulance speed', 0.5, min: 0.1, max: 0.9, unit: '× sound')],
  look: 'sky',
);

const emitGap = 0.6; // time between siren crests

Scene frame(Frame f) {
  final v = f.number('speed');
  final xs = [-3.5, -1.5, 0.4, 2.5][f.step]; // ambulance position
  final approaching = xs < 0;

  // Each earlier crest is a circle centred where the ambulance was when it emitted it.
  final waves = <Line>[];
  for (var k = 1; k <= 6; k++) {
    final cx = xs - v * k * emitGap;
    final r = k * emitGap;
    final pts = <P>[
      for (var i = 0; i <= 48; i++)
        P(cx + r * cos(2 * pi * i / 48), r * sin(2 * pi * i / 48)),
    ];
    waves.add(Line('w$k', pts, label: '', tone: 'muted'));
  }

  // Heard pitch relative to the siren's true pitch.
  final ratio = approaching ? 1 / (1 - v) : 1 / (1 + v);

  return Scene(
    caption: [
      'A siren sends out crests at a steady rate. This ambulance is still far away.',
      'Ahead of the ambulance the crests bunch up, so each one arrives sooner and the pitch rises.',
      'As it passes, the crests stop bunching ahead and start spreading behind.',
      'Behind the ambulance the crests are stretched apart, so the pitch sounds lower.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('Position', -8, 6, unit: 'm'),
        y: Axis('Across', -4, 4),
        lines: waves,
        dots: [
          Dot('listener', P(0, 0), label: 'Listener', tone: 'good'),
          Dot('amb', P(xs, 0), label: 'Ambulance', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Pitch', approaching ? 'higher' : 'lower'),
      Value('Heard / siren', (ratio * 100).round() / 100, unit: '×'),
    ],
  );
}