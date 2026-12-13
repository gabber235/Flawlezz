import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'How the eye focuses',
  steps: ['Object far away', 'Object close up'],
  inputs: [Input('distance', 'Object distance', 6, min: 0.3, max: 6, unit: 'm')],
  look: 'studio',
);

Scene frame(Frame f) {
  final d = f.number('distance');
  // 0 when the object is far, 1 when it is at the closest distance.
  final near = (1 - (d - 0.3) / 5.7).clamp(0.0, 1.0).toDouble();
  // Thin lens for far objects, thick lens for near objects.
  final focus = 0.3 + 0.4 * near;
  final thick = focus > 0.5;

  return Scene(
    caption: [
      'Light from a distant object arrives almost parallel. The lens is thin and bends it only a little.',
      'A close object sends diverging rays. The ciliary muscle thickens the lens so the rays still meet on the retina.',
    ][f.step],
    parts: [
      Diagram(
        things: [
          Subject('eye', 'human-eye', at: P(0, 0), size: 3.4,
            spots: [
              Spot('lens', label: 'Lens', tone: 'accent'),
              Spot('retina', label: 'Retina'),
              if (f.step == 1) Spot('ciliary-muscle', label: 'Ciliary muscle', tone: 'accent'),
            ],
            params: [Param('focus', focus)],
          ),
          Prop('obj', 'ball', label: 'Object', at: P(-2.2 - 0.5 * d, 0), size: 0.9, tone: 'accent', grab: 'distance'),
        ],
        links: [
          Link('obj', 'eye.light', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Distance', d, unit: 'm'),
      Value('Lens', thick ? 'thick' : 'thin'),
    ],
  );
}