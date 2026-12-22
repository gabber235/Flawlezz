import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The Pythagorean theorem',
  steps: ['Right triangle', 'Leg squares', 'Hypotenuse square', 'Compare areas'],
  inputs: [Input('a', 'Leg a', 4, min: 2, max: 6, unit: 'units')],
);

Scene frame(Frame f) {
  final a = f.number('a');

  const cx = 50.0; // right angle vertex x
  const cy = 62.0; // right angle vertex y
  const s = 6.0; // pixels per unit for leg a
  const legB = 24.0; // leg b (fixed at 4 units)

  final corner = P(cx, cy);
  final top = P(cx, cy - legB);
  final right = P(cx + s * a, cy);
  final topOut = P(cx + legB, cy - legB - s * a);
  final rightOut = P(cx + s * a + legB, cy - s * a);

  final caption = [
    'A right triangle has legs a and b, and a hypotenuse c opposite the right angle.',
    'Squares built on the legs have areas a² and b².',
    'The square built on the hypotenuse has area c². Drag the handle to change leg a.',
    'The two smaller squares together have the same area as the largest: a² + b² = c².',
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      Sketch([
        Poly('tri', [top, right, corner], closed: true, fill: false, tone: 'main'),
        if (f.step >= 1)
          Rect('sqA', P(cx, cy), s * a, s * a, tone: 'accent', fill: false),
        if (f.step >= 1)
          Rect('sqB', P(cx - legB, cy - legB), legB, legB, tone: 'other', fill: false),
        if (f.step >= 2)
          Poly('sqC', [top, right, rightOut, topOut], closed: true, fill: false, tone: 'good'),
        if (f.step >= 1)
          Label('lblA', P(cx + s * a / 2, cy + s * a / 2), 'a²'),
        if (f.step >= 1)
          Label('lblB', P(cx - legB / 2, cy - legB / 2), 'b²'),
        if (f.step >= 2)
          Label('lblC', P(cx + (s * a + legB) / 2, cy - (s * a + legB) / 2), 'c²'),
        Circle('handle', right, 2.5, tone: 'accent', grab: 'a'),
      ]),
    ],
    values: [
      Value('a²', a * a),
      Value('b²', 16),
      Value('a² + b²', a * a + 16),
      Value('c²', a * a + 16),
    ],
  );
}