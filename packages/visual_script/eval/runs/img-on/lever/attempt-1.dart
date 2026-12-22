import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The lever',
  steps: ['A plank and a load', 'The load arm', 'The effort arm', 'Law of the lever'],
  inputs: [Input('fulcrum', 'Fulcrum position', 4.0, min: 2.0, max: 8.0, unit: 'm')],
  look: 'studio',
);

Scene frame(Frame f) {
  final p = f.number('fulcrum');
  const load = 600.0;
  final loadArm = p - 1;
  final effortArm = 10 - p;
  final effort = load * loadArm / effortArm;
  final effortShown = (effort * 10).round() / 10;

  String hi(int i) => f.step == i ? 'accent' : 'main';

  final captions = <String>[
    'A plank rests on a fulcrum, with a heavy load on one end.',
    'The load arm is the distance from the fulcrum to the load.',
    'The effort arm is the distance from the fulcrum to where you push.',
    'Effort times effort arm equals load times load arm, so a longer effort arm needs less effort.',
  ];

  return Scene(
    caption: captions[f.step],
    parts: [
      Chart(
        x: Axis('Position', 0, 10, unit: 'm'),
        y: Axis('Height', 0, 4, unit: 'm'),
        lines: [
          Line('plank', [P(0, 2), P(10, 2)], label: 'Plank', tone: 'main'),
          Line('loadArm', [P(1, 0.6), P(p, 0.6)], label: 'Load arm', tone: hi(1), dashed: true),
          Line('effortArm', [P(p, 0.6), P(10, 0.6)], label: 'Effort arm', tone: hi(2), dashed: true),
        ],
        dots: [
          Dot('fulcrum', P(p, 1), label: 'Fulcrum', tone: 'accent', grab: 'fulcrum'),
          Dot('load', P(1, 2), label: 'Load 600 N', tone: f.step == 0 ? 'main' : 'other'),
        ],
        arrows: [
          Arrow('effort', P(10, 3.2), P(10, 2.2), label: 'Effort', tone: f.step == 3 ? 'good' : 'accent'),
        ],
      ),
    ],
    values: [
      Value('Load arm', loadArm, unit: 'm'),
      Value('Effort arm', effortArm, unit: 'm'),
      Value('Effort', effortShown, unit: 'N'),
    ],
  );
}