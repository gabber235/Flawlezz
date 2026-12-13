import 'package:visual/visual.dart';

const double volts = 6;

Visual visual() => Visual(
  title: "Ohm's law in a simple circuit",
  steps: ['Switch open', 'Switch closed'],
  inputs: [Input('resistance', 'Bulb resistance', 6, min: 2, max: 60, unit: 'Ω')],
);

Scene frame(Frame f) {
  final closed = f.step == 1;
  final r = f.number('resistance');
  final current = closed ? volts / r : 0.0;

  return Scene(
    caption: closed
        ? "The switch is closed, so the loop is complete. Ohm's law gives I = V ÷ R = 6 V ÷ ${r.toStringAsFixed(0)} Ω = ${current.toStringAsFixed(2)} A."
        : 'The switch is open, so the loop is broken and no current flows. The bulb stays off.',
    parts: [
      Sketch([
        // Wires
        Seg('wire-tl', P(20, 20), P(60, 20)),
        Seg('wire-tr', P(80, 20), P(140, 20)),
        Seg('wire-r1', P(140, 20), P(140, 42)),
        Seg('wire-r2', P(140, 58), P(140, 80)),
        Seg('wire-b', P(20, 80), P(140, 80)),
        Seg('wire-l1', P(20, 20), P(20, 40)),
        Seg('wire-l2', P(20, 60), P(20, 80)),

        // Battery: long plate is +, short plate is -
        Seg('plate-plus-1', P(12, 44), P(28, 44)),
        Seg('plate-minus', P(16, 50), P(24, 50)),
        Seg('plate-plus-2', P(12, 56), P(28, 56)),

        // Switch contacts and blade
        Circle('contact-a', P(60, 20), 1.5),
        Circle('contact-b', P(80, 20), 1.5),
        Seg(
          'blade',
          P(60, 20),
          closed ? P(80, 20) : P(72, 30),
          tone: closed ? 'good' : 'bad',
        ),

        // Bulb
        if (closed) Circle('glow', P(140, 50), 12, tone: 'accent', fill: false),
        Circle('bulb', P(140, 50), 8, tone: closed ? 'good' : 'muted'),

        // Conventional current flow, drawn only when the loop is closed
        if (closed) ...[
          Seg('flow-top', P(94, 20), P(104, 20), tone: 'accent', arrow: true),
          Seg('flow-right', P(140, 28), P(140, 36), tone: 'accent', arrow: true),
          Seg('flow-bottom', P(110, 80), P(100, 80), tone: 'accent', arrow: true),
          Seg('flow-left', P(20, 72), P(20, 66), tone: 'accent', arrow: true),
        ],

        // Labels
        Label('lbl-battery', P(20, 92), 'Battery'),
        Label('lbl-switch', P(70, 10), 'Switch'),
        Label('lbl-bulb', P(140, 92), 'Bulb'),
      ]),
    ],
    values: [
      Value('Voltage', volts, unit: 'V'),
      Value('Resistance', r, unit: 'Ω'),
      Value('Current', current, unit: 'A'),
    ],
  );
}