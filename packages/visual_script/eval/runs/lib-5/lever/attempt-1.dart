import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The lever',
  steps: ['Heavy load', 'Small effort', 'Law of the lever'],
  inputs: [Input('pivot', 'Fulcrum position', 50, min: 10, max: 90, unit: '%')],
  look: 'studio',
);

Scene frame(Frame f) {
  final p = f.number('pivot');
  final loadArm = 6 * p / 100;
  final effortArm = 6 - loadArm;
  const load = 600.0;
  final effort = load * loadArm / effortArm;
  return Scene(
    caption: [
      'A lever is a plank that turns on a fulcrum. This 600 N load sits on one end.',
      'A person pushes down on the other end. Moving the fulcrum changes how hard they must push.',
      'Effort times effort arm equals load times load arm. Drag the fulcrum to change the effort.',
    ][f.step],
    parts: [
      Diagram(
        things: [
          Prop('load', 'box', label: 'Load 600 N', at: P(-3, 0), size: 1.6,
              tone: f.step == 0 ? 'accent' : 'main'),
          Prop('effort', 'person', label: 'Effort', at: P(3, 0), size: 1.6,
              tone: f.step == 1 ? 'accent' : 'main'),
          Node('piv', 'Fulcrum', at: P(-3 + loadArm, 0), shape: 'round',
              tone: f.step == 2 ? 'accent' : 'main', grab: 'pivot'),
        ],
        links: [Link('load', 'effort', style: 'line', tone: 'main')],
      ),
    ],
    values: [
      Value('Load', '600 N'),
      Value('Load arm', '${loadArm.toStringAsFixed(1)} m'),
      Value('Effort arm', '${effortArm.toStringAsFixed(1)} m'),
      Value('Effort', '${effort.round()} N'),
    ],
  );
}