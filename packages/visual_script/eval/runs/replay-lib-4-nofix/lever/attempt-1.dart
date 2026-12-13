import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'A lever',
  steps: ['Move the fulcrum', 'Effort needed'],
  inputs: [Input('pos', 'Fulcrum position', 0.3, min: 0.2, max: 0.8)],
  look: 'sky',
);

Scene frame(Frame f) {
  final p = f.number('pos');
  // Law of the lever: load x load arm = effort x effort arm.
  final effort = 100 * p / (1 - p);
  final fulcrumAt = P(6 * p, -1.0 * p);
  return Scene(
    caption: [
      'Move the fulcrum along the plank. Where it sits sets how hard the load is to lift.',
      'Effort times its arm equals the load times its arm, so the effort needed is 100 N times the load arm over the effort arm.',
    ][f.step],
    parts: [
      Diagram(
        things: [
          Prop('load', 'box', label: 'Load 100 N', at: P(0, 0), size: 1.6, tone: 'main'),
          Prop('effort', 'person', label: 'Effort', at: P(6, -1), size: 1.4,
              tone: f.step == 1 ? 'accent' : 'main'),
          Prop('fulcrum', 'pin', label: 'Fulcrum', at: fulcrumAt, size: 1, tone: 'accent'),
        ],
        links: [
          Link('load', 'effort', style: 'line', tone: 'main'),
        ],
      ),
    ],
    values: [
      Value('Load arm', '${(p * 6).toStringAsFixed(1)} m'),
      Value('Effort arm', '${((1 - p) * 6).toStringAsFixed(1)} m'),
      Value('Effort needed', '${effort.toStringAsFixed(0)} N'),
    ],
  );
}