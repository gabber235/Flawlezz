import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'How the eye focuses',
  steps: ['Set the distance', 'Watch the lens'],
  inputs: [Input('dist', 'Object distance', 60, min: 10, max: 100, unit: 'cm')],
  look: 'body',
);

Scene frame(Frame f) {
  final dist = f.number('dist');
  final t = ((dist - 10) / 90).clamp(0.0, 1.0);
  final focus = 0.5 + 0.4 * (1 - t);
  final thick = focus > 0.7;
  final thin = focus < 0.6;
  final sharp = (focus - 0.5).abs() < 0.05;

  return Scene(
    caption: [
      'Light from an object passes the cornea and lens and meets on the retina.',
      'A near object needs a thicker lens to bend the rays more.',
    ][f.step],
    parts: [
      Diagram(
        things: [
          Subject('eye', 'human-eye', at: P(0, 0), size: 3.4,
              spots: [
                Spot('lens', label: 'Lens', tone: 'accent'),
                Spot('retina', label: 'Retina'),
              ],
              params: [Param('focus', focus)]),
          Prop('obj', 'ball', label: 'Object', at: P(-1.5 - dist / 25, 0),
              size: 0.9, tone: 'accent', grab: 'dist'),
        ],
        links: [Link('obj', 'eye.light', style: 'dashed', tone: 'accent')],
      ),
    ],
    values: [
      Value('Distance', '${dist.round()} cm'),
      Value('Lens', thick ? 'thick' : thin ? 'thin' : 'medium'),
      Value('Focus', sharp ? 'on retina' : thick ? 'in front' : 'behind'),
    ],
  );
}