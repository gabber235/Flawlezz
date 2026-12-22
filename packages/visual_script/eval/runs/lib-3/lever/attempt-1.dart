import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The lever',
  steps: ['Load and effort', 'Fulcrum near the load', 'Fulcrum near the effort'],
  inputs: [Input('fulcrum', 'Fulcrum position', 3, min: 1, max: 9, unit: 'm')],
  look: 'lab',
);

Scene frame(Frame f) {
  const load = 60.0;
  final pivot = f.number('fulcrum');
  final loadArm = pivot;
  final effortArm = 10 - pivot;
  final effort = load * loadArm / effortArm;
  final caption = [
    'A plank on a fulcrum lets a small effort lift a heavy load. Law: effort × effort arm = load × load arm.',
    'Move the fulcrum toward the load: the load arm shortens and less effort is needed.',
    'Move the fulcrum toward the effort: the effort arm shortens and more effort is needed.',
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      Chart(
        x: Axis('Position along plank', 0, 10, unit: 'm'),
        y: Axis('Height', -2, 3),
        lines: [
          Line('plank', [P(0, 0), P(10, 0)], label: 'Plank', tone: 'main'),
        ],
        dots: [
          Dot('loadPt', P(0, 0), label: 'Load 60 N', tone: f.step == 1 ? 'accent' : 'other'),
          Dot('effortPt', P(10, 0), label: 'Effort', tone: f.step == 2 ? 'accent' : 'main'),
          Dot('fulcrum', P(pivot, -0.6), label: 'Fulcrum', tone: 'accent', grab: 'fulcrum'),
        ],
        arrows: [
          Arrow('effort', P(9.5, 2), P(9.5, 0.3), label: 'Push down'),
        ],
      ),
    ],
    values: [
      Value('Load arm', loadArm, unit: 'm'),
      Value('Effort arm', effortArm, unit: 'm'),
      Value('Effort', effort, unit: 'N'),
    ],
  );
}