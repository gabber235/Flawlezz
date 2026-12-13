import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'A simple circuit',
  steps: ['Switch open', 'Switch closed', 'Change resistance'],
  inputs: [Input('resistance', 'Resistance', 6, min: 1, max: 20, unit: 'Ω')],
  look: 'lab',
);

Scene frame(Frame f) {
  final closed = f.step >= 1;
  final r = f.number('resistance');
  final current = closed ? (6 / r * 100).round() / 100 : 0.0;
  return Scene(
    caption: [
      'The switch is open, so the loop is broken and no current flows.',
      'Closing the switch completes the loop. Current flows and the bulb lights.',
      "Ohm's law: current equals voltage divided by resistance. Drag the slider to change R.",
    ][f.step],
    parts: [
      Diagram(
        things: [
          Prop('bat', 'battery', label: 'Battery 6 V', at: P(0, 1), size: 1.4),
          Prop(
            'sw',
            'switch',
            label: closed ? 'Switch closed' : 'Switch open',
            at: P(2, 0),
            tone: closed ? 'good' : 'bad',
          ),
          Prop(
            'bulb',
            'bulb',
            label: 'Bulb',
            at: P(4, 1),
            size: 1.4,
            tone: closed ? 'accent' : 'muted',
          ),
        ],
        links: [
          Link('bat', 'sw', style: 'line'),
          Link('sw', 'bulb', style: 'line'),
          Link('bulb', 'bat', style: 'line', bend: 0.3),
        ],
        tokens: [
          if (closed) Token('e1', 'bat', 'sw', label: 'e-', tone: 'accent'),
          if (closed) Token('e2', 'sw', 'bulb', label: 'e-', tone: 'accent'),
          if (closed) Token('e3', 'bulb', 'bat', label: 'e-', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Voltage', 6, unit: 'V'),
      Value('Resistance', r, unit: 'Ω'),
      Value('Current', current, unit: 'A'),
    ],
  );
}