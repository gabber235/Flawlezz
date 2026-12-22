// The kit keeps text readable where it places it on a filled area: a label
// in a faint ink gets its full ink there instead of failing the contrast
// check. The scene is a tutor answer whose muted dot label "C" sat on the
// filled squares at 4.2:1 before the fix.

import 'package:flutter_test/flutter_test.dart';
import 'package:visual_kit/library_io.dart';

import '../eval/harness.dart';

void main() {
  testWidgets('a muted label on filled squares passes the pixel check', (
    tester,
  ) async {
    final a = await tryVisual(
      tester,
      Answer(_pythagoras, 0, 'recorded', 0),
      library: loadLibrary('library/entries'),
    );
    expect(a.errors, isEmpty);
  });
}

const _pythagoras = r'''
import 'dart:math';

import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The Pythagorean theorem',
  steps: [
    'The right triangle',
    'Squares on the legs',
    'Square on the hypotenuse',
    'Compare the areas',
  ],
  inputs: [Input('leg', 'Leg a', 3, min: 1, max: 6, unit: '')],
  look: 'studio',
);

Scene frame(Frame f) {
  final a = f.number('leg');
  const b = 4.0;
  final c = sqrt(a * a + b * b);
  final s = f.step;
  String hi(int i) => s == i ? 'accent' : 'main';

  final captions = [
    'A right triangle has legs a and b and hypotenuse c.',
    'Each leg gets a square with the same side length as the leg.',
    'The hypotenuse gets a square too, with area c squared.',
    'The areas of the two small squares add up to the large one: a² + b² = c².',
  ];

  final lines = <Line>[
    Line('tri', [P(0, 0), P(a, 0), P(0, b)],
        label: 'Right triangle', tone: 'main', fill: true),
    if (s >= 1)
      Line('sqa', [P(0, 0), P(a, 0), P(a, -a), P(0, -a)],
          label: 'a²', tone: hi(1), fill: true),
    if (s >= 1)
      Line('sqb', [P(0, 0), P(0, b), P(-b, b), P(-b, 0)],
          label: 'b²', tone: hi(1), fill: true),
    if (s >= 2)
      Line('sqc', [P(a, 0), P(0, b), P(b, a + b), P(a + b, a)],
          label: 'c²', tone: hi(2), fill: true),
  ];

  final dots = <Dot>[
    Dot('C', P(0, 0), label: 'C', tone: 'muted'),
    Dot('A', P(a, 0), label: 'A', tone: 'accent', grab: 'leg'),
    Dot('B', P(0, b), label: 'B', tone: 'muted'),
  ];

  final values = <Value>[
    if (s >= 1) Value('a²', a * a),
    if (s >= 1) Value('b²', b * b),
    if (s >= 2) Value('c²', c * c),
    if (s >= 3) Value('a² + b²', a * a + b * b),
  ];

  return Scene(
    caption: captions[s],
    parts: [
      Chart(
        x: Axis('x', -b - 1, a + b + 1),
        y: Axis('y', -a - 1, a + b + 1),
        lines: lines,
        dots: dots,
      ),
    ],
    values: values,
  );
}''';
