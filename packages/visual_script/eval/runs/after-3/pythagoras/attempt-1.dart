import 'dart:math';
import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The Pythagorean theorem',
  steps: ['Right triangle', 'Squares on the legs', 'Square on the hypotenuse'],
  inputs: [Input('a', 'Leg a', 3, min: 1, max: 8)],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;
  final a = f.number('a');
  const b = 4.0;
  final c = sqrt(a * a + b * b);

  final origin = P(0, 0);
  final pb = P(a, 0); // end of leg a, draggable
  final pa = P(0, b); // end of leg b
  final pc = P(a + b, a); // outer corners of the square on the hypotenuse
  final pd = P(b, a + b);

  return Scene(
    caption: [
      'A right triangle has legs a and b and hypotenuse c, opposite the right angle.',
      'Squares on the legs have areas a² and b².',
      'The square on the hypotenuse has area c², which equals a² + b².',
    ][s],
    parts: [
      Chart(
        x: Axis('x', -5, 13),
        y: Axis('y', -9, 13),
        lines: [
          Line('tri', [origin, pb, pa], fill: true, tone: 'muted'),
          Line('legA', [origin, pb], label: 'a'),
          Line('legB', [origin, pa], label: 'b'),
          Line('hyp', [pa, pb], label: 'c'),
          if (s >= 1)
            Line('sqA', [origin, pb, P(a, -a), P(0, -a)],
                fill: true, tone: s == 1 ? 'accent' : 'main', label: 'a²'),
          if (s >= 1)
            Line('sqB', [origin, pa, P(-b, b), P(-b, 0)],
                fill: true, tone: s == 1 ? 'accent' : 'main', label: 'b²'),
          if (s >= 2)
            Line('sqC', [pa, pb, pc, pd], fill: true, tone: 'good', label: 'c²'),
        ],
        dots: [
          Dot('O', origin, label: 'C'),
          Dot('A', pa, label: 'A'),
          Dot('B', pb, label: 'B', tone: 'accent', grab: 'a'),
        ],
      ),
    ],
    values: [
      Value('Area on a', s >= 1 ? a * a : 0.0),
      Value('Area on b', s >= 1 ? b * b : 0.0),
      Value('Sum of a and b', s >= 2 ? a * a + b * b : 0.0),
      Value('Area on c', s >= 2 ? c * c : 0.0),
    ],
  );
}