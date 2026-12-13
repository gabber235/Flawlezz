import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Current in a simple circuit',
  steps: ['Switch open', 'Switch closed', 'Ohm\'s law'],
  inputs: [Input('R', 'Resistance', 6, min: 1, max: 12, unit: 'Ω')],
  look: 'lab',
);

Scene frame(Frame f) {
  final r = f.number('R');
  const volts = 6.0;
  final closed = f.step >= 1;
  final amps = closed ? volts / r : 0.0;
  return Scene(
    caption: [
      'With the switch open the loop is broken, so no current flows and the bulb stays off.',
      'Closing the switch completes the loop. Current flows from the battery and the bulb lights.',
      'Ohm\'s law: current equals voltage divided by resistance. A higher resistance gives less current.',
    ][f.step],
    parts: [
      Diagram(
        things: [
          Prop('bat', 'battery', label: '6 V', at: P(0, 2), size: 1.2),
          Prop('sw', 'switch', label: 'Switch', at: P(3, 0), tone: closed ? 'good' : 'accent'),
          Prop('bulb', 'bulb', label: 'R = ${r.toStringAsFixed(0)} Ω', at: P(6, 2), size: 1.2, tone: closed ? 'good' : 'muted'),
        ],
        links: [
          Link('bat', 'sw', style: 'line'),
          Link('sw', 'bulb', style: 'line'),
          Link('bulb', 'bat', style: 'line'),
        ],
        tokens: [
          if (closed) Token('i1', 'bat', 'sw', label: 'I', tone: 'accent'),
          if (closed) Token('i2', 'bulb', 'bat', label: 'I', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Voltage', volts, unit: 'V'),
      Value('Current', amps, unit: 'A'),
    ],
  );
}