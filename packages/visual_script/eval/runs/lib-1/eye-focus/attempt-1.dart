import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'How the eye focuses',
  steps: ['Move the object'],
  inputs: [Input('distance', 'Object distance', 2.0, min: 0.5, max: 4, unit: 'm')],
  look: 'body',
);

Scene frame(Frame f) {
  final d = f.number('distance');
  // Near object (small d): thick lens. Far object (large d): thin lens.
  final focus = (1 - (d - 0.5) / 3.5).clamp(0.0, 1.0);
  final lens = focus > 0.6 ? 'Thick, bends light more' : focus < 0.4 ? 'Thin, bends light less' : 'Medium';
  return Scene(
    caption: 'Light from the object passes the cornea and lens and meets on the retina. '
        'For a near object the lens thickens; for a far one it thins.',
    parts: [
      Diagram(things: [
        Prop('obj', 'flame', label: 'Object', at: P(-2.6 - d * 0.5, 0), size: 1, tone: 'accent', grab: 'distance'),
        Subject('eye', 'human-eye', at: P(0, 0), size: 3.4,
            spots: [Spot('lens', label: 'Lens'), Spot('retina', label: 'Retina')],
            params: [Param('focus', focus)]),
      ]),
    ],
    values: [
      Value('Distance', d, unit: 'm'),
      Value('Lens', lens),
    ],
  );
}