import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The lever',
  steps: ['Plank and load', 'Move the fulcrum', 'Law of the lever'],
  inputs: [
    Input('load', 'Load', 300, min: 100, max: 600, unit: 'N'),
    Input('fulcrum', 'Fulcrum position', 2.5, min: 1, max: 9, unit: 'm'),
  ],
  look: 'studio',
);

Scene frame(Frame f) {
  final load = f.number('load');
  final p = f.number('fulcrum');
  final effortArm = 10 - p;
  final effort = load * p / effortArm;
  const k = 0.05;
  const arrowLen = 0.4;
  final leftY = 1 + k * p;
  final rightY = 1 - k * effortArm;
  final caption = [
    'The plank turns about the fulcrum, so a small effort can lift a heavy load.',
    'Moving the fulcrum closer to the load shortens the load arm, so less effort is needed.',
    'Law of the lever: effort × effort arm = load × load arm. The two turning effects balance.',
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      Chart(
        x: Axis('Position along plank', 0, 10, unit: 'm'),
        y: Axis('Height', 0, 3, unit: 'm'),
        ground: true,
        lines: [
          Line('plank', [P(0, leftY), P(10, rightY)], label: 'Plank', tone: 'main'),
          Line('support', [P(p - 0.5, 0), P(p, 1), P(p + 0.5, 0)], label: '', tone: 'muted'),
        ],
        dots: [
          Dot('fulcrum', P(p, 1), label: 'Fulcrum', tone: f.step == 1 ? 'accent' : 'main', grab: 'fulcrum'),
        ],
        arrows: [
          Arrow('load', P(0, leftY), P(0, leftY - arrowLen), label: 'Load'),
          Arrow('effort', P(10, rightY), P(10, rightY - arrowLen), label: 'Effort'),
        ],
      ),
    ],
    values: [
      Value('Load arm', p, unit: 'm'),
      Value('Effort arm', effortArm, unit: 'm'),
      Value('Effort', effort.round(), unit: 'N'),
      Value('Load × load arm', (load * p).round(), unit: 'N·m'),
      Value('Effort × effort arm', (effort * effortArm).round(), unit: 'N·m'),
    ],
  );
}