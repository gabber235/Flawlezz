import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Current in a simple circuit',
  steps: ['Switch open', 'Switch closed', 'Ohm\'s law'],
  inputs: [Input('resistance', 'Resistance', 6, min: 2, max: 30, unit: 'Ω')],
  look: 'lab',
);

Scene frame(Frame f) {
  final r = f.number('resistance');
  const volts = 6.0;
  final closed = f.step >= 1;
  final current = closed ? volts / r : 0.0;
  return Scene(
    caption: [
      'The switch is open, so the loop is broken and no current flows.',
      'The switch is closed, the loop is complete, and current flows round it.',
      'Ohm\'s law: current equals voltage divided by resistance. Change R to see I change.',
    ][f.step],
    parts: [
      Diagram(
        things: [
          Prop('bat', 'battery', label: 'Battery', at: P(0, 1), tone: 'main'),
          Prop('sw', 'switch', label: closed ? 'Closed' : 'Open', at: P(2, 0), tone: closed ? 'good' : 'bad'),
          Prop('res', 'resistor', label: 'R = ${r.round()} Ω', at: P(4, 1), tone: 'accent'),
          Prop('bulb', 'bulb', label: 'Bulb', at: P(2, 2), tone: closed ? 'good' : 'muted'),
        ],
        links: [
          Link('bat', 'sw'),
          Link('sw', 'res'),
          Link('res', 'bulb'),
          Link('bulb', 'bat'),
        ],
        tokens: [
          if (closed) Token('e1', 'bat', 'sw', label: 'I', tone: 'accent'),
          if (closed) Token('e2', 'res', 'bulb', label: 'I', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Current I', current, unit: 'A'),
      Value('Voltage V', volts, unit: 'V'),
      Value('Resistance', r.round(), unit: 'Ω'),
      Value('Ohm\'s law', 'I = V / R'),
    ],
  );
}