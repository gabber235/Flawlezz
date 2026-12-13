import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'A simple circuit',
  steps: ['Switch open', 'Switch closed', "Ohm's law"],
  inputs: [
    Input('voltage', 'Battery voltage', 12, min: 1, max: 12, unit: 'V'),
    Input('resistance', 'Resistance', 6, min: 1, max: 20, unit: 'Ω'),
  ],
);

Scene frame(Frame f) {
  final v = f.number('voltage');
  final r = f.number('resistance');
  final closed = f.step >= 1;
  final current = closed ? v / r : 0.0;
  final shownCurrent = (current * 100).round() / 100;
  // The wiper moves along the resistor as the resistance changes.
  final wiperX = 62 + (r - 1) / 19 * 36;

  return Scene(
    caption: [
      'The switch is open, so the loop is broken and no current flows. The bulb stays dark.',
      'The switch is closed, so the loop is complete. Current leaves the positive terminal, goes round the loop and lights the bulb.',
      "Ohm's law: current equals voltage divided by resistance. Drag the wiper or the slider to change R.",
    ][f.step],
    parts: [
      Sketch([
        // Battery on the left edge
        Seg('wireLeftTop', P(20, 20), P(20, 46)),
        Seg('wireLeftBottom', P(20, 54), P(20, 80)),
        Seg('batteryLong', P(12, 46), P(28, 46), tone: 'accent'),
        Seg('batteryShort', P(16, 54), P(24, 54), tone: 'accent'),
        Label('batteryName', P(40, 50), 'Battery'),
        Label('plus', P(7, 40), '+'),
        Label('minus', P(7, 60), '-'),

        // Switch on the top wire
        Seg('wireTopLeft', P(20, 20), P(60, 20)),
        Seg('wireTopRight', P(74, 20), P(138, 20)),
        closed
            ? Seg('blade', P(60, 20), P(74, 20))
            : Seg('blade', P(60, 20), P(72, 8)),
        Circle('contact', P(74, 20), 1.5, fill: true),
        Label('switchName', P(67, 32), 'Switch'),

        // Bulb on the right edge
        Seg('wireRightTop', P(138, 20), P(138, 43)),
        Seg('wireRightBottom', P(138, 57), P(138, 80)),
        Circle(
          'bulb',
          P(138, 50),
          7,
          tone: closed ? 'good' : 'muted',
          fill: closed,
        ),
        Label('bulbName', P(152, 50), 'Bulb'),

        // Variable resistor on the bottom edge, controlled by the wiper
        Seg('wireBottomRight', P(138, 80), P(98, 80)),
        Seg('wireBottomLeft', P(62, 80), P(20, 80)),
        Rect('resistor', P(62, 76), 36, 8, tone: 'muted', fill: false),
        Seg('wiperArm', P(wiperX, 70), P(wiperX, 76), tone: 'accent'),
        Circle('wiper', P(wiperX, 70), 2.5, tone: 'accent', grab: 'resistance'),
        Label('resistanceName', P(80, 93), 'Resistance'),

        // Current arrows, shown only when the loop is complete
        if (closed) ...[
          Seg('flowTop', P(30, 20), P(46, 20), tone: 'accent', arrow: true),
          Seg('flowRight', P(138, 26), P(138, 36), tone: 'accent', arrow: true),
          Seg('flowBottomRight', P(128, 80), P(112, 80), tone: 'accent', arrow: true),
          Seg('flowBottomLeft', P(54, 80), P(36, 80), tone: 'accent', arrow: true),
        ],

        // Ohm's law formula, shown on the last step
        if (f.step == 2)
          Label('formula', P(100, 36), 'I = V / R', big: true, tone: 'accent'),
      ]),
    ],
    values: [
      Value('Voltage', v, unit: 'V'),
      Value('Resistance', r, unit: 'Ω'),
      Value('Current', shownCurrent, unit: 'A'),
    ],
  );
}