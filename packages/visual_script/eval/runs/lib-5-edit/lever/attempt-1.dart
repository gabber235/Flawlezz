import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The law of the lever',
  steps: ['Load and effort', 'Fulcrum near the load', 'Fulcrum near the effort', 'Balanced'],
  inputs: [Input('fulcrum', 'Fulcrum position', 3, min: 1, max: 9, unit: 'm')],
  look: 'studio',
);

Scene frame(Frame f) {
  const load = 60.0;
  final p = f.number('fulcrum');
  final loadArm = p;
  final effortArm = 10 - p;
  final effort = load * loadArm / effortArm;
  return Scene(
    caption: [
      'A plank on a fulcrum lifts a heavy load with a small effort at the far end.',
      'Moving the fulcrum toward the load shortens the load arm, so the effort rises.',
      'Moving it toward the effort lengthens the effort arm, so less effort is needed.',
      'Effort times effort arm equals load times load arm: 60 N times 0 m balances with the fulcrum placed where the moments match.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('Position', 0, 10, unit: 'm'),
        y: Axis('Height', 0, 4),
        lines: [
          Line('plank', [P(0, 1.5), P(10, 1.5)], label: 'Plank', tone: 'main'),
        ],
        dots: [
          Dot('fulc', P(p, 1.5), label: 'Fulcrum', tone: 'accent', grab: 'fulcrum'),
        ],
        arrows: [
          Arrow('load', P(0, 3.5), P(0, 1.6), label: 'Load 60 N'),
          Arrow('effort', P(10, 0.2), P(10, 1.4), label: 'Effort'),
        ],
      ),
    ],
    values: [
      Value('Load arm', '${loadArm.toStringAsFixed(1)} m'),
      Value('Effort arm', '${effortArm.toStringAsFixed(1)} m'),
      Value('Effort', '${effort.toStringAsFixed(0)} N'),
    ],
  );
}