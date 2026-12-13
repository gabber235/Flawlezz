import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'A simple circuit',
  steps: ['Open switch', 'Switch closed', 'Current flows', "Ohm's law"],
  inputs: [Input('resistance', 'Resistance', 6, min: 1, max: 12, unit: 'Ω')],
  look: 'lab',
);

Scene frame(Frame f) {
  final r = f.number('resistance');
  final closed = f.step >= 1;
  final lit = f.step >= 2;
  final current = closed ? (6 / r * 100).round() / 100 : 0.0;
  return Scene(
    caption: [
      'With the switch open, the loop is broken and no current flows.',
      'Closing the switch completes the loop, so charge can move around it.',
      'Current leaves the battery, passes the resistor and lights the bulb.',
      'Ohm\'s law: current equals voltage divided by resistance, I = V / R. Change the resistance to see the current change.',
    ][f.step],
    parts: [
      Diagram(
        things: [
          Prop('bat', 'battery', label: 'Battery 6 V', at: P(0, 2), size: 1.4),
          Prop('sw', 'switch', label: 'Switch', at: P(2, 0), tone: closed ? 'good' : 'bad'),
          Prop('res', 'resistor', label: 'Resistor', at: P(4, 0), tone: f.step == 3 ? 'accent' : 'main'),
          Prop('bulb', 'bulb', label: 'Bulb', at: P(6, 2), size: 1.4, tone: lit ? 'good' : 'muted'),
        ],
        links: [
          Link('bat', 'sw', style: 'line', tone: closed ? 'accent' : 'muted'),
          Link('sw', 'res', style: 'line', tone: closed ? 'accent' : 'muted'),
          Link('res', 'bulb', style: 'line', tone: closed ? 'accent' : 'muted'),
          Link('bulb', 'bat', style: 'line', tone: closed ? 'accent' : 'muted', bend: 0.3),
        ],
        tokens: [if (lit) Token('flow', 'bat', 'sw', label: 'I', tone: 'accent')],
      ),
    ],
    values: [
      Value('Switch', closed ? 'closed' : 'open'),
      Value('Resistance', r, unit: 'Ω'),
      Value('Current', current, unit: 'A'),
      Value("Ohm's law", 'I = 6 V / R'),
    ],
  );
}