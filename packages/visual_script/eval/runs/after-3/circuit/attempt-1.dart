import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'A simple circuit',
  steps: ['Switch open', 'Switch closed', 'Change resistance'],
  inputs: [Input('resistance', 'Resistance', 12, min: 2, max: 60, unit: 'Ω')],
  look: 'studio',
);

Scene frame(Frame f) {
  final r = f.number('resistance');
  final closed = f.step >= 1;
  final amps = closed ? 6 / r : 0.0;
  final caption = [
    'The switch is open, so the loop is broken and no current flows.',
    'The switch is closed, so current flows around the loop and the bulb lights.',
    'Current equals voltage divided by resistance: I = V / R.',
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      Diagram(
        things: <Thing>[
          Prop('batt', 'battery', label: 'Battery 6 V', at: P(0, 1)),
          Node('sw', closed ? 'Closed' : 'Open',
              sub: 'switch',
              shape: 'pill',
              at: P(2, 0),
              tone: f.step == 0 ? 'accent' : 'main'),
          Prop('bulb', 'bulb',
              label: 'Bulb',
              at: P(4, 1),
              tone: closed ? 'good' : 'muted'),
        ],
        links: <Link>[
          Link('batt', 'sw', style: 'line'),
          Link('sw', 'bulb', style: 'line'),
          Link('bulb', 'batt', style: 'line', bend: 0.5),
        ],
        tokens: <Token>[
          if (closed) Token('e1', 'batt', 'sw', label: 'I', tone: 'accent'),
          if (closed) Token('e2', 'sw', 'bulb', label: 'I', tone: 'accent'),
          if (closed) Token('e3', 'bulb', 'batt', label: 'I', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Voltage', 6, unit: 'V'),
      Value('Resistance', r, unit: 'Ω'),
      Value('Current', (amps * 100).round() / 100, unit: 'A'),
    ],
  );
}