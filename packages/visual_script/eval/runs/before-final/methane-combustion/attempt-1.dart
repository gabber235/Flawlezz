import 'dart:math';

import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Burning methane',
  steps: ['Reactants', 'Bonds break', 'Atoms regroup', 'Products'],
  inputs: [],
);

const _captions = [
  'Methane and two oxygen molecules react. Each line is a bond.',
  'Bonds break: the C-H bonds and the O=O bonds are pulled apart.',
  'The freed atoms regroup and form new bonds.',
  'Products: one carbon dioxide (CO2) and two water molecules (H2O). Atom counts match.',
];

const _symbol = {
  'C': 'C',
  'H1': 'H', 'H2': 'H', 'H3': 'H', 'H4': 'H',
  'O1': 'O', 'O2': 'O', 'O3': 'O', 'O4': 'O',
};

// (atom a, atom b, is double bond)
const _reactantBonds = <(String, String, bool)>[
  ('C', 'H1', false),
  ('C', 'H2', false),
  ('C', 'H3', false),
  ('C', 'H4', false),
  ('O1', 'O2', true),
  ('O3', 'O4', true),
];

const _productBonds = <(String, String, bool)>[
  ('C', 'O1', true),
  ('C', 'O2', true),
  ('O3', 'H1', false),
  ('O3', 'H2', false),
  ('O4', 'H3', false),
  ('O4', 'H4', false),
];

double _radius(String id) => id.startsWith('H') ? 4.0 : 5.0;

Map<String, (double, double)> _positions(int step) {
  if (step < 2) {
    // Step 1 pushes the atoms apart so the broken bonds read as separated.
    final s = step == 1 ? 3.0 : 0.0;
    return {
      'C': (24.0, 50.0),
      'H1': (24.0, 32.0 - s),
      'H2': (24.0, 68.0 + s),
      'H3': (10.0 - s, 50.0),
      'H4': (38.0 + s, 50.0),
      'O1': (56.0 - s, 30.0 - s),
      'O2': (78.0 + s, 30.0 - s),
      'O3': (56.0 - s, 70.0 + s),
      'O4': (78.0 + s, 70.0 + s),
    };
  }
  return {
    'C': (128.0, 20.0),
    'O1': (106.0, 20.0),
    'O2': (150.0, 20.0),
    'O3': (112.0, 62.0),
    'H1': (104.0, 74.0),
    'H2': (120.0, 74.0),
    'O4': (146.0, 62.0),
    'H3': (138.0, 74.0),
    'H4': (154.0, 74.0),
  };
}

Scene frame(Frame f) {
  final step = f.step;
  final pos = _positions(step);
  final bonds = step < 2 ? _reactantBonds : _productBonds;
  final tone = switch (step) {
    0 => 'main',
    1 => 'bad',
    2 => 'accent',
    _ => 'good',
  };
  final dashed = step == 1 || step == 2;
  final shapes = <Shape>[];

  if (step < 2) {
    shapes.add(Label('plus', P(46, 50), '+', tone: 'main'));
    shapes.add(Seg('arrow', P(86, 50), P(100, 50), tone: 'muted', arrow: true));
  }

  for (final (a, b, dbl) in bonds) {
    final p = pos[a]!;
    final q = pos[b]!;
    final dx = q.$1 - p.$1;
    final dy = q.$2 - p.$2;
    final len = sqrt(dx * dx + dy * dy);
    final ux = dx / len;
    final uy = dy / len;
    final nx = -uy;
    final ny = ux;
    final rp = _radius(a);
    final rq = _radius(b);
    for (var k = 0; k < (dbl ? 2 : 1); k++) {
      final off = dbl ? (k == 0 ? -2.0 : 2.0) : 0.0;
      shapes.add(Seg(
        'bond-$a-$b-$k',
        P(p.$1 + ux * rp + nx * off, p.$2 + uy * rp + ny * off),
        P(q.$1 - ux * rq + nx * off, q.$2 - uy * rq + ny * off),
        tone: tone,
        dashed: dashed,
      ));
    }
  }

  for (final id in _symbol.keys) {
    final p = pos[id]!;
    shapes.add(Circle('atom-$id', P(p.$1, p.$2), _radius(id), tone: 'main', fill: false));
    shapes.add(Label('lbl-$id', P(p.$1, p.$2), _symbol[id]!, tone: 'main'));
  }

  return Scene(
    caption: _captions[step],
    parts: [Sketch(shapes)],
  );
}