import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Pythagorean theorem',
  steps: ['The triangle', 'Squares on the legs', 'Square on the hypotenuse', 'Compare the areas'],
  inputs: [Input('a', 'Leg a', 4, min: 1, max: 6, unit: '')],
  look: 'studio',
);

Scene frame(Frame f) {
  final step = f.step;
  final a = f.number('a');
  const b = 3.0; // leg b is fixed
  final tri = <P>[P(0, 0), P(a, 0), P(0, b)];
  // Squares built outward from each side of the triangle.
  final sqA = <P>[P(0, 0), P(a, 0), P(a, -a), P(0, -a)];
  final sqB = <P>[P(0, 0), P(0, b), P(-b, b), P(-b, 0)];
  final sqC = <P>[P(a, 0), P(0, b), P(b, a + b), P(a + b, a)];
  final captions = [
    'A right triangle: legs a and b meet at a right angle, and the hypotenuse c lies opposite it.',
    'Each leg has a square built on it. Their areas are a² and b².',
    'The hypotenuse has a square too, with area c².',
    'a² + b² = c². Drag vertex A, or change leg a, and the areas keep matching.',
  ];
  return Scene(
    caption: captions[step],
    parts: [
      Chart(
        x: Axis('x', -4, 10),
        y: Axis('y', -7, 10),
        lines: [
          Line('tri', tri, label: 'Triangle', tone: 'main', fill: true),
          if (step >= 1)
            Line('sqA', sqA, label: 'a²', tone: step == 1 ? 'accent' : 'good', fill: true),
          if (step >= 1)
            Line('sqB', sqB, label: 'b²', tone: step == 1 ? 'accent' : 'good', fill: true),
          if (step >= 2)
            Line('sqC', sqC, label: 'c²', tone: step >= 2 ? (step == 2 ? 'accent' : 'good') : 'main', fill: true),
        ],
        dots: [
          Dot('C', P(0, 0), label: 'C', tone: 'muted'),
          Dot('A', P(a, 0), label: 'A', tone: 'main', grab: 'a'),
          Dot('B', P(0, b), label: 'B', tone: 'main'),
        ],
      ),
    ],
    values: [
      Value('a²', a * a),
      Value('b²', b * b),
      if (step >= 2) Value('c²', a * a + b * b),
    ],
  );
}