import 'package:visual/visual.dart';

const int volts = 6;

Visual visual() => Visual(
  title: 'A simple circuit',
  steps: ['Open switch', 'Close switch', 'Change resistance'],
  inputs: [Input('R', 'Resistance', 6, min: 2, max: 24, unit: 'Ω')],
);

Scene frame(Frame f) {
  final r = f.number('R');
  final closed = f.step >= 1;
  final i = closed ? volts / r : 0.0;
  final shown = (i * 100).round() / 100;

  final caption = [
    'The switch is open, so the loop is broken and no current flows.',
    'The switch is closed, the loop is complete, and current flows through the bulb.',
    "Ohm's law: I = V / R = $volts V / ${r.round()} Ω = $shown A.",
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      Diagram(
        things: [
          Prop('bat', 'battery', label: 'Battery', at: P(0, 1), tone: 'main'),
          Node(
            'sw',
            closed ? 'Switch closed' : 'Switch open',
            at: P(2, 0),
            shape: 'pill',
            tone: closed ? 'good' : 'bad',
          ),
          Prop(
            'bulb',
            'bulb',
            label: 'Bulb',
            at: P(4, 1),
            tone: closed ? 'accent' : 'muted',
          ),
        ],
        links: [
          Link('bat', 'sw', style: 'line', tone: 'main'),
          Link(
            'sw',
            'bulb',
            label: closed ? 'I = $shown A' : 'no current',
            style: 'line',
            tone: closed ? 'accent' : 'muted',
          ),
          Link('bulb', 'bat', style: 'line', tone: 'main', bend: 0.4),
        ],
        tokens: [
          if (closed) Token('e1', 'bat', 'sw', tone: 'accent'),
          if (closed) Token('e2', 'sw', 'bulb', tone: 'accent'),
          if (closed) Token('e3', 'bulb', 'bat', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Voltage', volts, unit: 'V'),
      Value('Resistance', r, unit: 'Ω'),
      Value('Current', shown, unit: 'A'),
    ],
  );
}