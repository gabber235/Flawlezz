import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'How the eye focuses',
  steps: ['Trace the light', 'Lens shape'],
  inputs: [Input('distance', 'Object distance', 6, min: 0.25, max: 6, unit: 'm')],
  look: 'lab',
);

Scene frame(Frame f) {
  final d = f.number('distance');
  // Nearer objects need more bending, so the lens thickens as 1/distance grows.
  final closeness = ((1 / d - 1 / 6) / (4 - 1 / 6)).clamp(0.0, 1.0).toDouble();
  final focus = 0.1 + 0.8 * closeness;
  final lens = focus < 0.35
      ? 'thin: far object'
      : focus > 0.65
          ? 'thick: near object'
          : 'medium';
  final objX = -1.3 - (d / 6) * 3.0;

  return Scene(
    caption: [
      'Light from the object passes the cornea and lens and meets on the retina. Drag the object to move it.',
      'For a near object the lens bulges and bends the light more, so the rays still meet on the retina.',
    ][f.step],
    parts: [
      Diagram(
        things: [
          Prop('obj', 'flame', label: 'Object', at: P(objX, 0), size: 1, tone: 'accent', grab: 'distance'),
          Subject(
            'eye',
            'human-eye',
            at: P(0, 0),
            size: 3.4,
            spots: [
              Spot('lens', label: 'Lens', tone: f.step == 1 ? 'accent' : 'main'),
              Spot('retina', label: 'Retina'),
            ],
            params: [Param('focus', focus)],
          ),
        ],
        links: [
          Link('obj', 'eye.light', style: 'dashed', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Distance', '${d.toStringAsFixed(2)} m'),
      Value('Lens', lens),
    ],
  );
}