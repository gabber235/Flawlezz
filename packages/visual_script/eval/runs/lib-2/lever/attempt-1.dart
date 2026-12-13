import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The lever',
  steps: ['Move the fulcrum', 'Law of the lever', 'Effort needed'],
  inputs: [Input('fulcrum', 'Fulcrum position', 3, min: 1, max: 9, unit: 'm')],
  look: 'studio',
);

Scene frame(Frame f) {
  final p = f.number('fulcrum');
  const load = 100.0;
  final loadArm = p;
  final effortArm = 10 - p;
  final effort = (load * loadArm / effortArm * 10).roundToDouble() / 10;
  final caption = [
    'The plank turns about the fulcrum. Drag the fulcrum to move it along the plank.',
    'Balance of moments: effort × effort arm = load × load arm.',
    'The closer the fulcrum is to the load, the less effort is needed to lift it.',
  ][f.step];
  return Scene(
    caption: caption,
    parts: [
      Chart(
        x: Axis('Along plank', 0, 10, unit: 'm'),
        y: Axis('Height', 0, 4, unit: 'm'),
        lines: [
          Line('plank', [P(0, 1.2), P(10, 1.2)], label: 'Plank', tone: 'main'),
          Line('support', [P(p - 0.5, 0), P(p + 0.5, 0), P(p, 1.2)], label: 'Support', tone: 'muted', fill: true),
        ],
        dots: [
          Dot('fulcrum', P(p, 1.2), label: 'Fulcrum', tone: 'accent', grab: 'fulcrum'),
        ],
        arrows: [
          Arrow('load', P(0, 3), P(0, 1.3), label: 'Load', tone: 'main'),
          Arrow('effort', P(10, 3), P(10, 1.3), label: 'Effort', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Load', load, unit: 'N'),
      Value('Load arm', loadArm, unit: 'm'),
      Value('Effort arm', effortArm, unit: 'm'),
      Value('Effort', effort, unit: 'N'),
    ],
  );
}