import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Pythagorean theorem',
  steps: ['The right triangle', 'Squares on the legs', 'Squares on the hypotenuse'],
  inputs: [Input('a', 'Leg a', 3, min: 1, max: 5)],
  look: 'studio',
);

Scene frame(Frame f) {
  final a = f.number('a');
  const b = 4.0;
  final c2 = a * a + b * b;
  return Scene(
    caption: [
      'A right triangle has legs a and b, and the hypotenuse c opposite the right angle.',
      'The square on leg a has area a², and the square on leg b has area b².',
      'The square on the hypotenuse has area c², which equals a² + b². Drag the corner to change a.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('x', -6, 12),
        y: Axis('y', -6, 12),
        lines: [
          Line('tri', [P(0, 0), P(a, 0), P(0, b), P(0, 0)], label: 'Right triangle', tone: 'main'),
          if (f.step >= 1)
            Line('sqA', [P(0, 0), P(a, 0), P(a, -a), P(0, -a)], label: 'a²', tone: 'accent', fill: true),
          if (f.step >= 1)
            Line('sqB', [P(0, 0), P(-b, 0), P(-b, b), P(0, b)], label: 'b²', tone: 'accent', fill: true),
          if (f.step >= 2)
            Line('sqC', [P(a, 0), P(a + b, a), P(b, a + b), P(0, b)], label: 'c²', tone: 'good', fill: true),
        ],
        dots: [
          Dot('cornerA', P(a, 0), label: 'a', tone: 'accent', grab: 'a'),
          Dot('cornerB', P(0, b), label: 'b', tone: 'main'),
        ],
      ),
    ],
    values: [
      Value('a²', a * a),
      Value('b²', b * b),
      if (f.step >= 2) Value('c²', c2),
    ],
  );
}