import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Current in a simple circuit',
  steps: ['Switch open', 'Switch closed', "Ohm's law"],
  inputs: [Input('resistance', 'Resistance', 6, min: 1, max: 20, unit: 'Ω')],
  look: 'lab',
);

Scene frame(Frame f) {
  final r = f.number('resistance');
  final closed = f.step > 0;
  final current = closed ? 6 / r : 0.0;
  final shown = (current * 100).round() / 100;

  final caption = [
    'The switch is open, so the loop is broken and no current flows.',
    'Closing the switch completes the loop. Current flows from the battery through the bulb and back.',
    "Ohm's law: I = V ÷ R. With V = 6 V and R = ${r.toStringAsFixed(1)} Ω, the current is ${shown.toStringAsFixed(2)} A.",
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      Diagram(
        things: [
          Prop('bat', 'battery', label: 'Battery 6 V', at: P(0, 1.5), size: 1.4, tone: 'main'),
          Prop(
            'sw',
            'switch',
            label: closed ? 'Closed' : 'Open',
            at: P(2, 0),
            tone: closed ? 'main' : 'bad',
          ),
          Prop(
            'bulb',
            'bulb',
            label: 'Bulb ${r.toStringAsFixed(1)} Ω',
            at: P(4, 1.5),
            size: 1.4,
            tone: closed ? 'good' : 'muted',
          ),
        ],
        links: [
          Link('bat', 'sw', style: 'line'),
          Link('sw', 'bulb', style: 'line'),
          Link('bulb', 'bat', style: 'line'),
        ],
        tokens: [
          if (closed) ...[
            Token('t1', 'bat', 'sw'),
            Token('t2', 'sw', 'bulb'),
            Token('t3', 'bulb', 'bat'),
          ],
        ],
      ),
    ],
    values: [
      Value('Voltage', 6, unit: 'V'),
      Value('Resistance', r, unit: 'Ω'),
      Value('Current', shown, unit: 'A'),
    ],
  );
}