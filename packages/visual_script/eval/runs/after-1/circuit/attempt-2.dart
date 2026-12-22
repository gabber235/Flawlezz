import 'package:visual/visual.dart';

const double volts = 6.0;

Visual visual() => Visual(
  title: 'Current in a simple circuit',
  steps: ['Switch open', 'Switch closed', 'Ohm\'s law'],
  inputs: [
    Input('resistance', 'Bulb resistance', 3.0, min: 1.0, max: 12.0, unit: 'Ω'),
  ],
  look: 'studio',
);

Scene frame(Frame f) {
  final r = f.number('resistance');
  final closed = f.step > 0;
  final current = closed ? volts / r : 0.0;
  final shown = (current * 100).round() / 100;
  final wireStyle = closed ? 'line' : 'dashed';
  final wireTone = closed ? 'main' : 'muted';

  final caption = [
    'The switch is open, so the loop is broken. No current flows and the bulb stays off.',
    'Closing the switch completes the loop. Current flows from the battery, through the bulb, and back.',
    'Ohm\'s law: I = V / R = ${volts.toStringAsFixed(0)} / ${r.toStringAsFixed(1)} = $shown A. Change R to see I change.',
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      Diagram(
        layout: 'ring',
        things: [
          Prop('bat', 'battery', label: '${volts.toStringAsFixed(0)} V'),
          Node(
            'sw',
            'Switch',
            sub: closed ? 'closed' : 'open',
            shape: 'box',
            tone: closed ? 'good' : 'accent',
          ),
          Prop(
            'bulb',
            'bulb',
            label: 'Bulb',
            tone: closed ? 'good' : 'muted',
          ),
        ],
        links: [
          Link('bat', 'sw', style: wireStyle, tone: wireTone),
          Link(
            'sw',
            'bulb',
            label: closed ? '$shown A' : '',
            style: wireStyle,
            tone: wireTone,
          ),
          Link('bulb', 'bat', style: wireStyle, tone: wireTone),
        ],
        tokens: [
          if (closed) Token('e1', 'bat', 'sw', label: 'e-', tone: 'accent'),
          if (closed) Token('e2', 'sw', 'bulb', label: 'e-', tone: 'accent'),
          if (closed) Token('e3', 'bulb', 'bat', label: 'e-', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Voltage', volts, unit: 'V'),
      Value('Resistance', r, unit: 'Ω'),
      Value('Current', closed ? shown : 0.0, unit: 'A'),
    ],
  );
}