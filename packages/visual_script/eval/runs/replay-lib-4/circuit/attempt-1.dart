import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'A simple circuit',
  steps: ['Switch open', 'Switch closed', "Ohm's law"],
  inputs: [Input('r', 'Resistance', 6, min: 2, max: 18, unit: 'Ω')],
  look: 'lab',
);

Scene frame(Frame f) {
  final r = f.number('r');
  final closed = f.step >= 1;
  final amps = closed ? double.parse((9 / r).toStringAsFixed(2)) : 0.0;
  final caption = [
    'The switch is open, so the loop is broken and no current flows.',
    'The switch is closed. Current flows from the battery through the bulb and back.',
    "Ohm's law: current equals voltage divided by resistance, so I = 9 V / R.",
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      Diagram(
        things: [
          Prop('bat', 'battery', label: 'Battery 9 V', at: P(0, 2), size: 1.4),
          Prop('sw', 'switch',
              label: closed ? 'Switch closed' : 'Switch open',
              at: P(2, 0),
              tone: f.step == 0 ? 'accent' : 'main'),
          Prop('res', 'resistor',
              label: 'R = ${r.round()} Ω',
              at: P(4, 0),
              tone: f.step == 2 ? 'accent' : 'main'),
          Prop('bulb', 'bulb',
              label: closed ? 'Lit' : 'Dark',
              at: P(4, 2),
              tone: closed ? 'good' : 'muted'),
        ],
        links: [
          Link('bat', 'sw', style: 'line'),
          Link('sw', 'res', style: 'line'),
          Link('res', 'bulb', style: 'line'),
          Link('bulb', 'bat', style: 'line'),
        ],
        tokens: [
          if (closed) Token('cur', 'bat', 'sw', label: 'I', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Resistance', r.round(), unit: 'Ω'),
      Value('Current', amps, unit: 'A'),
    ],
  );
}