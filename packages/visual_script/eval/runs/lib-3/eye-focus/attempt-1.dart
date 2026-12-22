import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'How the eye focuses',
  steps: ['Move the object', 'Watch the lens'],
  inputs: [
    Input('near', 'Object closeness', 0.0, min: 0, max: 1),
  ],
  look: 'studio',
);

Scene frame(Frame f) {
  final near = f.number('near');
  // Far object: thin lens. Near object: lens thickens to keep the image on the retina.
  final focus = 0.35 + 0.5 * near;
  final objectX = -5.6 + 2.8 * near;
  final thick = near > 0.5;

  return Scene(
    caption: thick
        ? 'A near object sends diverging rays, so the lens thickens to bend them onto the retina.'
        : 'A distant object sends nearly parallel rays, so a thin lens focuses them on the retina.',
    parts: [
      Diagram(
        things: [
          Subject('eye', 'human-eye', at: P(0, 0), size: 3.4,
              spots: [Spot('lens', label: 'Lens', tone: 'accent'), Spot('fovea', label: 'Fovea')],
              params: [Param('focus', focus)]),
          Prop('object', 'ball', label: 'Object', at: P(objectX, -1.6), size: 0.8, grab: 'near', tone: 'accent'),
        ],
        links: [
          Link('object', 'eye.light', style: 'dashed', tone: 'muted'),
        ],
        tokens: [
          Token('ray', 'object', 'eye.light', label: 'light', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Object', thick ? 'close' : 'far'),
      Value('Lens', thick ? 'thick' : 'thin'),
    ],
  );
}