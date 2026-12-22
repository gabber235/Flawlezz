import 'dart:math';

import 'package:visual/visual.dart';

// Fixed coefficients: y = a x^2 + b x + c with b = 2 and c = -3.
const double bCoef = 2;
const double cCoef = -3;

Visual visual() => Visual(
  title: 'How a shapes y = ax^2 + bx + c',
  steps: ['The curve', 'The vertex', 'Crossings', 'Compare'],
  inputs: [Input('a', 'Coefficient a', 1, min: -2, max: 2)],
  look: 'studio',
);

// a = 0 would be a straight line, so keep |a| at least 0.2.
double effectiveA(double a) {
  if (a.abs() < 0.2) return a < 0 ? -0.2 : 0.2;
  return a;
}

double yOf(double a, double x) => a * x * x + bCoef * x + cCoef;

double _r(double v) => (v * 100).round() / 100;

// Sample the parabola and keep only points inside the chart's y range.
Line curveLine(double a, String id, String label, String tone, bool dashed) {
  final pts = <P>[];
  for (var i = 0; i <= 160; i++) {
    final x = -8 + i * 0.1;
    final y = yOf(a, x);
    if (y.abs() <= 10) pts.add(P(x, y));
  }
  return Line(id, pts, label: label, tone: tone, dashed: dashed);
}

// Real solutions of a x^2 + b x + c = 0, sorted. Empty if none.
List<double> rootsOf(double a) {
  final disc = bCoef * bCoef - 4 * a * cCoef;
  if (disc < -1e-9) return [];
  if (disc <= 1e-9) return [-bCoef / (2 * a)];
  final s = sqrt(disc);
  final r = [(-bCoef - s) / (2 * a), (-bCoef + s) / (2 * a)];
  r.sort();
  return r;
}

Scene frame(Frame f) {
  final a = effectiveA(f.number('a'));
  final s = f.step;
  final h = -bCoef / (2 * a);
  final k = yOf(a, h);
  final crossings = rootsOf(a);
  final shown = crossings.where((x) => x.abs() <= 8).toList();
  final opens = a > 0 ? 'up' : 'down';

  final captions = [
    'With a = ${_r(a)} the curve opens $opens. Larger |a| makes it narrower; smaller |a| makes it wider.',
    'The vertex is the lowest point if a > 0, or the highest if a < 0. It sits at x = -b/(2a) = ${_r(h)}, y = ${_r(k)}.',
    crossings.isEmpty
        ? 'No crossings: the curve never reaches the x axis, so y = 0 has no solution.'
        : crossings.length == 1
            ? 'The curve just touches the x axis at x = ${_r(crossings[0])}.'
            : 'The curve crosses the x axis at x = ${_r(crossings[0])} and x = ${_r(crossings[1])}, where y = 0.',
    'Dashed is the curve for a = 1. Changing a stretches the parabola vertically; a negative a makes it open downward.',
  ];

  return Scene(
    caption: captions[s],
    parts: [
      Chart(
        x: Axis('x', -8, 8),
        y: Axis('y', -10, 10),
        lines: [
          if (s == 3) curveLine(1, 'ref', 'a = 1', 'muted', true),
          curveLine(a, 'curve', 'Your curve', 'main', false),
          if (s >= 1)
            Line(
              'axis',
              [P(h, -10), P(h, 10)],
              label: 'Axis of symmetry',
              tone: 'muted',
              dashed: true,
            ),
        ],
        dots: [
          if (s >= 1) Dot('vertex', P(h, k), label: 'Vertex', tone: 'accent'),
          if (s >= 2)
            for (var i = 0; i < shown.length; i++)
              Dot(
                'root$i',
                P(shown[i], 0),
                label: 'x = ${_r(shown[i])}',
                tone: 'good',
              ),
        ],
      ),
    ],
    values: [
      Value('a', _r(a)),
      if (s >= 1) Value('Vertex x', _r(h)),
      if (s >= 1) Value('Vertex y', _r(k)),
      if (s >= 2) Value('Crossings', crossings.length),
    ],
  );
}