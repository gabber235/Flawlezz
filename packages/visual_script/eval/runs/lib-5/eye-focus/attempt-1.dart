import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'How the eye focuses light',
  steps: ['Far object', 'Near object', 'Your choice'],
  inputs: [Input('near', 'Object distance', 0.5, min: 0, max: 1)],
  look: 'body',
);

Scene frame(Frame f) {
  final near = f.step == 0 ? 0.0 : f.step == 1 ? 1.0 : f.number('near');
  final focus = 0.3 + 0.4 * near;
  final thick = near > 0.5 ? 'thick' : 'thin';
  final spots = <Spot>[
    Spot('lens', label: 'Lens', tone: 'accent'),
    Spot('retina', label: 'Retina', tone: 'accent'),
  ];
  return Scene(
    caption: [
      'A far object sends almost parallel rays into the eye. The cornea and a thin lens bring them to a focus on the retina.',
      'A near object sends diverging rays. The ciliary muscle makes the lens thicker, so it bends the rays more.',
      'Move the object nearer or further. The lens thickens or thins to keep the rays meeting on the retina.',
    ][f.step],
    parts: [
      Diagram(
        things: [
          Prop('obj', 'star', label: 'Object', at: P(-3.4, 0), size: 1.2, tone: 'accent'),
          Subject('eye', 'human-eye', at: P(0, 0), size: 3.4, spots: spots, params: [Param('focus', focus)]),
        ],
        links: [Link('obj', 'eye.light', style: 'dashed', tone: 'accent')],
      ),
    ],
    values: [
      Value('Object', near > 0.5 ? 'near' : 'far'),
      Value('Lens', thick),
      Value('Rays meet', 'on the retina'),
    ],
  );
}