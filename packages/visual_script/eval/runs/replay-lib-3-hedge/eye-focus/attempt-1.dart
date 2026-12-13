import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'How the eye focuses',
  steps: ['Far object', 'Near object'],
  inputs: [Input('distance', 'Object distance', 1.0, min: 0, max: 1)],
  look: 'body',
);

Scene frame(Frame f) {
  final d = f.number('distance').clamp(0.0, 1.0);
  final focus = 0.5 + 0.5 * (1 - d);
  final sharp = focus < 0.6;
  final meet = focus > 0.6 ? 'in front of retina' : 'on the retina';
  return Scene(
    caption: f.step == 0
        ? 'A far object sends nearly parallel rays. A thin lens bends them onto the retina.'
        : 'A near object sends diverging rays. The ciliary muscle thickens the lens so the rays still meet on the retina.',
    parts: [
      Diagram(things: [
        Subject('eye', 'human-eye', at: P(0, 0), size: 3.4,
            spots: [Spot('lens', label: 'Lens'), Spot('retina', label: 'Retina')],
            params: [Param('focus', focus)]),
        Prop('object', 'star', label: 'Object', at: P(
            d > 0.5 ? -3.2 : -2.2, -1.2), size: 0.8, tone: 'accent'),
      ]),
    ],
    values: [
      Value('Lens thickness', focus.toStringAsFixed(2)),
      Value('Rays meet', meet),
      Value('Image', sharp ? 'sharp' : 'blurred'),
    ],
  );
}