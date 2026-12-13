import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The lever',
  steps: ['Load on the plank', 'Move the fulcrum', 'Law of the lever'],
  inputs: [
    Input('fulcrum', 'Fulcrum distance from load', 2, min: 1, max: 9, unit: 'm'),
    Input('effort', 'Effort applied', 40, min: 10, max: 100, unit: 'N'),
  ],
  look: 'lab',
);

Scene frame(Frame f) {
  const load = 100.0;
  const length = 10.0;
  final d = f.number('fulcrum');
  final applied = f.number('effort');
  final needed = load * d / (length - d);
  final advantage = (length - d) / d;
  final tilt = ((applied - needed) / 50).clamp(-1.0, 1.0);
  String hi(int i) => f.step == i ? 'accent' : 'main';
  final caption = [
    'A plank rests on a fulcrum. A 100 N load sits on one end, and effort pushes down on the other.',
    'Moving the fulcrum closer to the load lowers the effort needed to lift it.',
    'Balance the moments: load × load arm = effort × effort arm, so effort = 100 × d ÷ (10 − d).',
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      Diagram(
        things: [
          Subject(
            's',
            'balance-scale',
            at: P(0, 0),
            size: 3.2,
            spots: [
              if (f.step == 1) Spot('pivot', label: 'Fulcrum', tone: 'accent'),
            ],
            params: [Param('tilt', tilt)],
          ),
          Node('load', 'Load 100 N', at: P(-3, 1.8), tone: hi(0)),
          Node('effort', 'Effort ${applied.toInt()} N', at: P(3, 1.8), tone: hi(0)),
        ],
        links: [
          Link('s.leftLoad', 'load'),
          Link('s.rightLoad', 'effort'),
        ],
      ),
    ],
    values: [
      Value('Load', load, unit: 'N'),
      Value('Effort needed', needed, unit: 'N'),
      Value('Advantage', advantage, unit: 'x'),
    ],
  );
}