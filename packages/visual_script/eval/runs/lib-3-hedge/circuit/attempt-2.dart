import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Ohm\'s law in a circuit',
  steps: ['Switch open', 'Switch closed', 'Current flows', 'Change resistance'],
  inputs: [Input('resistance', 'Resistance', 6, min: 1, max: 24, unit: 'Ω')],
  look: 'lab',
);

Scene frame(Frame f) {
  const volts = 6.0;
  final r = f.number('resistance');
  final closed = f.step >= 1;
  final amps = closed ? volts / r : 0.0;
  const captions = <String>[
    'The switch is open, so the loop is broken and no current flows.',
    'Closing the switch completes the loop. The bulb is ready to light.',
    'Current flows round the loop and the bulb lights.',
    "Ohm's law: I = V ÷ R. Raising the resistance lowers the current.",
  ];
  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(
        things: [
          Prop('bat', 'battery', label: 'Battery 6 V', at: P(0, 2), size: 1.4, tone: 'main'),
          Prop('sw', 'switch', label: closed ? 'Switch closed' : 'Switch open', at: P(2, 0), tone: closed ? 'good' : 'bad'),
          Prop('bulb', 'bulb', label: 'Bulb', at: P(4, 2), size: 1.4, tone: closed ? 'accent' : 'muted'),
          Prop('res', 'resistor', label: 'Resistor', at: P(2, 4), tone: 'main'),
        ],
        links: [
          Link('bat', 'sw', style: 'line'),
          Link('sw', 'bulb', style: 'line'),
          Link('bulb', 'res', style: 'line'),
          Link('res', 'bat', style: 'line'),
        ],
        tokens: [
          if (f.step >= 2) Token('i1', 'bat', 'sw', label: 'I', tone: 'accent'),
          if (f.step >= 2) Token('i2', 'sw', 'bulb', label: 'I', tone: 'accent'),
          if (f.step >= 2) Token('i3', 'bulb', 'res', label: 'I', tone: 'accent'),
          if (f.step >= 2) Token('i4', 'res', 'bat', label: 'I', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Voltage', volts, unit: 'V'),
      Value('Resistance', r, unit: 'Ω'),
      Value('Current', amps, unit: 'A'),
    ],
  );
}