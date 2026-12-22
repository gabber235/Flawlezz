import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Closing a circuit',
  steps: ['Switch open', 'Switch closed', 'Change resistance', "Ohm's law"],
  inputs: [Input('r', 'Resistance', 6, min: 1, max: 12, unit: 'Ω')],
  look: 'lab',
);

Scene frame(Frame f) {
  final r = f.number('r');
  const v = 6.0;
  final i = v / r;
  final closed = f.step >= 1;
  String hi(int s) => f.step == s ? 'accent' : 'main';

  final caption = [
    'The switch is open, so the loop is broken and no current flows.',
    'Closing the switch completes the loop. Current flows from the battery through the bulb and back.',
    'Use the slider to raise the resistance. Less current flows, and the bulb dims.',
    "Ohm's law: current equals voltage divided by resistance, I = V ÷ R.",
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      Diagram(
        things: [
          Prop('batt', 'battery', label: 'Battery 6 V', at: P(0, 2), size: 1.2, tone: hi(0)),
          Prop('sw', 'switch', label: closed ? 'Switch closed' : 'Switch open', at: P(2, 0), tone: closed ? 'good' : 'bad'),
          Prop('bulb', 'bulb', label: 'Bulb', at: P(4, 2), size: 1.2, tone: closed ? 'good' : 'muted'),
          Prop('res', 'resistor', label: 'R = ${r.toStringAsFixed(0)} Ω', at: P(2, 4), tone: hi(2)),
        ],
        links: [
          Link('batt', 'sw', style: 'line'),
          Link('sw', 'bulb', style: 'line'),
          Link('bulb', 'res', style: 'line'),
          Link('res', 'batt', style: 'line'),
        ],
        tokens: [
          if (closed) Token('e1', 'batt', 'sw', label: 'e⁻', tone: 'accent'),
          if (closed) Token('e2', 'sw', 'bulb', label: 'e⁻', tone: 'accent'),
          if (closed) Token('e3', 'bulb', 'res', label: 'e⁻', tone: 'accent'),
          if (closed) Token('e4', 'res', 'batt', label: 'e⁻', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Voltage', '6 V'),
      Value('Resistance', '${r.toStringAsFixed(0)} Ω'),
      Value('Current', closed ? '${i.toStringAsFixed(2)} A' : '0 A'),
    ],
  );
}