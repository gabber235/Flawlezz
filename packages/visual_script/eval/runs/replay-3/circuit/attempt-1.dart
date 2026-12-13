import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'A simple circuit',
  steps: ['Open', 'Close', 'Change R'],
  inputs: [Input('resistance', 'Bulb resistance', 6, min: 1, max: 24, unit: 'Ω')],
);

Scene frame(Frame f) {
  final r = f.integer('resistance');
  const volts = 12.0;
  final closed = f.step >= 1;
  final current = closed ? volts / r : 0.0;
  final caption = [
    'The switch is open, so the loop is broken and no current flows.',
    'Closing the switch completes the loop. Current flows from the battery through the bulb.',
    'Current equals voltage divided by resistance, I = V / R. Move the slider and watch the current change.',
  ][f.step];
  final lit = closed && current > 0;

  return Scene(
    caption: caption,
    parts: [
      Diagram(
        things: [
          Prop('battery', 'battery', label: 'Battery', at: P(0, 1), tone: 'main'),
          Node('switch', closed ? 'Closed' : 'Open',
              at: P(2, 0), shape: 'pill', tone: closed ? 'good' : 'bad'),
          Prop('bulb', 'bulb', label: 'Bulb', at: P(4, 1), tone: lit ? 'good' : 'muted'),
        ],
        links: [
          Link('battery', 'switch', style: 'line', tone: closed ? 'accent' : 'muted'),
          Link('switch', 'bulb', style: 'line', tone: closed ? 'accent' : 'muted'),
          Link('bulb', 'battery', style: 'line', bend: 0.3, tone: closed ? 'accent' : 'muted'),
        ],
        tokens: [
          if (closed) Token('flow', 'battery', 'switch', label: 'I', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Voltage', volts, unit: 'V'),
      Value('Resistance', r.toDouble(), unit: 'Ω'),
      Value('Current', (current * 100).round() / 100, unit: 'A'),
    ],
  );
}