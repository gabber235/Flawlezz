import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'A simple circuit',
  steps: ['Switch open', 'Switch closed', 'Change resistance'],
  inputs: [Input('r', 'Resistance', 6, min: 2, max: 12, unit: 'Ω')],
  look: 'lab',
);

Scene frame(Frame f) {
  final r = f.number('r');
  final closed = f.step >= 1;
  final current = closed ? (6 / r * 100).round() / 100 : 0.0;
  String hi(int i) => f.step == i ? 'accent' : 'main';

  final captions = [
    'With the switch open, the loop is broken and no current flows.',
    'Closing the switch completes the loop. Current flows and the bulb lights.',
    'Ohm\'s law: current equals voltage divided by resistance, so I = 6 V / R.',
  ];

  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(
        things: [
          Prop('bat', 'battery', label: 'Battery 6 V', at: P(0, 0), size: 1.2, tone: 'main'),
          Prop('sw', 'switch', label: 'Switch', at: P(2.4, 0), size: 1.2,
              tone: f.step == 0 ? 'bad' : 'good'),
          Prop('bulb', 'bulb', label: 'Bulb', at: P(2.4, 2.4), size: 1.2,
              tone: closed ? 'accent' : 'muted'),
          Prop('res', 'resistor', label: 'Resistor ${r.round()} Ω', at: P(0, 2.4), size: 1.2,
              tone: hi(2)),
        ],
        links: [
          Link('bat', 'sw', style: 'line'),
          Link('sw', 'bulb', style: 'line'),
          Link('bulb', 'res', style: 'line'),
          Link('res', 'bat', style: 'line'),
        ],
        tokens: [
          if (closed) Token('e', 'bat', 'sw', label: 'e-', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Current', current, unit: 'A'),
      Value('Resistance', r, unit: 'Ω'),
    ],
  );
}