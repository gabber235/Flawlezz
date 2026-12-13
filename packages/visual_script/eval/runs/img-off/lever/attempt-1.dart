import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The lever',
  steps: ['Load and effort', 'Law of the lever', 'Move the fulcrum'],
  inputs: [Input('fulcrum', 'Fulcrum position', 30, min: 10, max: 90, unit: '%')],
  look: 'lab',
);

Scene frame(Frame f) {
  final fulcrum = f.number('fulcrum');
  const load = 100.0;
  final loadArm = fulcrum;
  final effortArm = 100 - fulcrum;
  final effort = load * loadArm / effortArm;
  final caption = [
    'A heavy load sits at one end of the plank and a small effort pushes down at the other end.',
    'Effort times effort arm equals load times load arm. The longer effort arm means less effort is needed.',
    'Moving the fulcrum toward the load shortens the load arm, so a smaller effort lifts it.',
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      Diagram(things: [
        Subject(
          's',
          'balance-scale',
          at: P(0, 0),
          size: 4,
          spots: [
            Spot('leftPan', label: 'Load ${load.round()} N', tone: 'main'),
            Spot('rightPan', label: 'Effort ${effort.round()} N', tone: 'accent'),
            Spot('pivot', label: 'Fulcrum ${fulcrum.round()}%', tone: f.step == 2 ? 'accent' : 'main'),
          ],
          params: [Param('tilt', 0.5)],
        ),
      ]),
    ],
    values: [
      Value('Load', load, unit: 'N'),
      Value('Effort', effort.roundToDouble(), unit: 'N'),
      Value('Load arm', loadArm.roundToDouble(), unit: '%'),
      Value('Effort arm', effortArm.roundToDouble(), unit: '%'),
    ],
  );
}