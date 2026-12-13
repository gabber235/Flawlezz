import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The lever',
  steps: ['Move the fulcrum', 'Compare the arms'],
  inputs: [Input('fulcrum', 'Fulcrum position', 5, min: 2, max: 8, unit: 'm')],
  look: 'studio',
);

Scene frame(Frame f) {
  const load = 300.0;
  final p = f.number('fulcrum');
  final loadArm = p - 1;
  final effortArm = 9 - p;
  final effort = load * loadArm / effortArm;
  final yL = 2 + 0.15 * (p - 1);
  final yR = 2 + 0.15 * (p - 9);
  return Scene(
    caption: [
      'Effort × effort arm = load × load arm. Drag the fulcrum to change the arms.',
      'The longer the effort arm, the less effort is needed to lift the same load.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('Position', 0, 10, unit: 'm'),
        y: Axis('Height', 0, 5, unit: 'm'),
        ground: true,
        lines: [
          Line('stand', [P(p, 0), P(p, 2)], tone: 'muted'),
          Line('plank', [P(1, yL), P(9, yR)], label: 'Plank', tone: 'main'),
        ],
        dots: [
          Dot('fulcrum', P(p, 2), label: 'Fulcrum', tone: 'accent', grab: 'fulcrum'),
        ],
        arrows: [
          Arrow('load', P(1, yL + 1.2), P(1, yL), label: 'Load 300 N', tone: 'main'),
          Arrow('effort', P(9, yR + 1.2), P(9, yR),
              label: 'Effort', tone: f.step == 1 ? 'accent' : 'main'),
        ],
      ),
    ],
    values: [
      Value('Effort', effort, unit: 'N'),
      Value('Load arm', loadArm, unit: 'm'),
      Value('Effort arm', effortArm, unit: 'm'),
    ],
  );
}