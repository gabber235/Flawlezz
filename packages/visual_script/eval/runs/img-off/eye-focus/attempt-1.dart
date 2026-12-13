import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'How the eye focuses',
  steps: ['Light enters', 'Far object', 'Near object'],
  inputs: [Input('distance', 'Object distance', 0.5, min: 0, max: 1)],
  look: 'body',
);

Scene frame(Frame f) {
  final d = f.number('distance');
  // Lens thickness follows the object: near objects need a thicker lens.
  final focus = 0.3 + 0.4 * d;
  final sharp = (focus - 0.5).abs() < 0.1;
  final thick = focus > 0.6;
  final thin = focus < 0.4;

  final caption = [
    'Light from an object enters the eye through the cornea and lens.',
    'A far object sends nearly parallel rays, so the lens stays thin.',
    'A near object sends spreading rays, so the lens thickens to bend them more.',
  ][f.step];

  final state = sharp
      ? 'The rays meet on the fovea, so the image is sharp.'
      : thick
          ? 'The lens is too thick: rays meet in front of the retina.'
          : thin
              ? 'The lens is too thin: rays meet behind the retina.'
              : '';

  final objX = -5 + 2.5 * d;

  return Scene(
    caption: sharp ? caption : '$caption $state',
    parts: [
      Diagram(
        things: [
          Subject(
            'eye',
            'human-eye',
            at: P(0, 0),
            size: 3.4,
            spots: [
              Spot('lens', label: 'Lens', tone: 'accent'),
              Spot('fovea', label: 'Fovea', tone: 'good'),
            ],
            params: [Param('focus', focus)],
          ),
          Prop(
            'obj',
            'ball',
            label: 'Object',
            at: P(objX, 0),
            size: 0.8,
            grab: 'distance',
            tone: 'accent',
          ),
        ],
        links: [
          Link('obj', 'eye.light', style: 'dashed', tone: 'accent'),
        ],
        tokens: [
          Token('ray', 'obj', 'eye.light', label: 'light', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Lens', thick ? 'thick' : thin ? 'thin' : 'adjusted'),
      Value('Image', sharp ? 'sharp' : 'blurred'),
    ],
  );
}