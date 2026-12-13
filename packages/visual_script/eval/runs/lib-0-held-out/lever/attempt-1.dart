import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The law of the lever',
  steps: ['The lever', 'Name the arms', 'Balance the moments', 'Move the fulcrum'],
  inputs: [
    Input('fulcrum', 'Fulcrum position', 3, min: 1.5, max: 8.5, unit: 'm'),
    Input('load', 'Load', 600, min: 100, max: 1000, unit: 'N'),
  ],
  look: 'studio',
);

Scene frame(Frame f) {
  final p = f.number('fulcrum');
  final load = f.number('load');
  final ratio = p / (10 - p);
  final effort = load * ratio;
  final len = (ratio * 1.2).clamp(0.4, 2.4).toDouble();
  final shown = f.step >= 1;

  return Scene(
    caption: [
      'A plank pivots on a fulcrum. A heavy load on one side is lifted by a small effort on the other.',
      'The load arm runs from the fulcrum to the load. The effort arm runs from the fulcrum to the effort.',
      'Balance needs equal moments: effort × effort arm = load × load arm, so effort = load × load arm ÷ effort arm.',
      'Move the fulcrum toward the load and the effort falls. Move it away from the load and the effort rises.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('Position along plank', 0, 10, unit: 'm'),
        y: Axis('Height', 0, 5),
        ground: true,
        lines: [
          Line('plank', [P(0, 3), P(10, 3)], label: 'Plank', tone: 'main'),
          Line('support', [P(p - 0.5, 0), P(p, 3), P(p + 0.5, 0)], tone: 'muted'),
          if (shown)
            Line('loadArm', [P(0, 4.2), P(p, 4.2)],
                label: 'Load arm', tone: 'other', dashed: true),
          if (shown)
            Line('effortArm', [P(p, 4.2), P(10, 4.2)],
                label: 'Effort arm', tone: 'other', dashed: true),
        ],
        dots: [
          Dot('fulcrum', P(p, 3), label: 'Fulcrum', tone: 'accent', grab: 'fulcrum'),
        ],
        arrows: [
          Arrow('load', P(0, 3), P(0, 1.8), label: 'Load'),
          Arrow('effort', P(10, 3), P(10, 3 - len), label: 'Effort'),
        ],
      ),
    ],
    values: [
      Value('Load arm', p.toStringAsFixed(1), unit: 'm'),
      Value('Effort arm', (10 - p).toStringAsFixed(1), unit: 'm'),
      Value('Effort', effort.round(), unit: 'N'),
      Value('Advantage', '${(1 / ratio).toStringAsFixed(1)}×'),
    ],
  );
}