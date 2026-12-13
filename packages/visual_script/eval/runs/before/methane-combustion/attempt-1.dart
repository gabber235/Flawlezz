import 'dart:math';

import 'package:visual/visual.dart';

const double atomR = 6;

const captions = [
  'Methane (CH4) and two oxygen molecules (O2) are the reactants. Together they hold 9 atoms.',
  'Heat pulls on the C-H and O=O bonds, stretching them until they are ready to snap.',
  'All the bonds have broken. The carbon, hydrogen and oxygen atoms are now separate.',
  'The atoms regroup: one carbon bonds to two oxygens, and each remaining oxygen bonds to two hydrogens.',
  'New bonds form one CO2 and two H2O. The atom count is still 9, so the equation balances.',
];

class Atom {
  final String id;
  final String sym;
  final double x;
  final double y;

  const Atom(this.id, this.sym, this.x, this.y);
}

Visual visual() => Visual(
  title: 'Burning methane',
  steps: ['Reactants', 'Stretch', 'Break', 'Regroup', 'Products'],
);

String toneOf(String sym) =>
    sym == 'C' ? 'main' : (sym == 'H' ? 'other' : 'accent');

List<Atom> layout(int step) {
  if (step <= 1) {
    final stretch = step == 1;
    return [
      Atom('C', 'C', 34, 50),
      Atom('H1', 'H', 34, stretch ? 18 : 28),
      Atom('H2', 'H', 34, stretch ? 82 : 72),
      Atom('H3', 'H', stretch ? 8 : 12, 50),
      Atom('H4', 'H', stretch ? 62 : 56, 50),
      Atom('O1', 'O', stretch ? 88 : 92, 28),
      Atom('O2', 'O', stretch ? 124 : 116, 28),
      Atom('O3', 'O', stretch ? 88 : 92, 72),
      Atom('O4', 'O', stretch ? 124 : 116, 72),
    ];
  }
  if (step == 2) {
    return [
      Atom('C', 'C', 40, 50),
      Atom('H1', 'H', 18, 25),
      Atom('H2', 'H', 18, 75),
      Atom('H3', 'H', 62, 22),
      Atom('H4', 'H', 62, 78),
      Atom('O1', 'O', 100, 25),
      Atom('O2', 'O', 138, 25),
      Atom('O3', 'O', 100, 75),
      Atom('O4', 'O', 138, 75),
    ];
  }
  // Steps 3 and 4: the regrouped CO2 and two H2O molecules.
  return [
    Atom('O1', 'O', 24, 30),
    Atom('C', 'C', 50, 30),
    Atom('O2', 'O', 76, 30),
    Atom('O3', 'O', 30, 72),
    Atom('H1', 'H', 16, 90),
    Atom('H2', 'H', 44, 90),
    Atom('O4', 'O', 110, 72),
    Atom('H3', 'H', 96, 90),
    Atom('H4', 'H', 124, 90),
  ];
}

// A bond drawn edge to edge between two atoms. `off` shifts the line
// sideways, so two offset lines make a double bond.
Seg bond(
  String id,
  Map<String, P> at,
  String a,
  String b, {
  String tone = 'main',
  bool dashed = false,
  double off = 0,
}) {
  final p = at[a]!;
  final q = at[b]!;
  final dx = q.x - p.x;
  final dy = q.y - p.y;
  final len = sqrt(dx * dx + dy * dy);
  final ux = dx / len;
  final uy = dy / len;
  final nx = -uy * off;
  final ny = ux * off;
  return Seg(
    id,
    P(p.x + ux * atomR + nx, p.y + uy * atomR + ny),
    P(q.x - ux * atomR + nx, q.y - uy * atomR + ny),
    tone: tone,
    dashed: dashed,
  );
}

Scene frame(Frame f) {
  final step = f.step;
  final atoms = layout(step);
  final at = {for (final a in atoms) a.id: P(a.x, a.y)};

  final reactants = step <= 1;
  final bad = step == 1;
  final btone = bad ? 'bad' : 'main';
  final products = step == 4;
  final molecules = (step == 2 || step == 3) ? 0 : 3;

  return Scene(
    caption: captions[step],
    parts: [
      Sketch([
        for (final a in atoms) ...[
          Circle(
            'ring_${a.id}',
            P(a.x, a.y),
            atomR,
            tone: toneOf(a.sym),
            fill: false,
          ),
          Label('sym_${a.id}', P(a.x, a.y), a.sym, tone: toneOf(a.sym)),
        ],
        if (reactants) ...[
          bond('b1', at, 'C', 'H1', tone: btone, dashed: bad),
          bond('b2', at, 'C', 'H2', tone: btone, dashed: bad),
          bond('b3', at, 'C', 'H3', tone: btone, dashed: bad),
          bond('b4', at, 'C', 'H4', tone: btone, dashed: bad),
          bond('d1a', at, 'O1', 'O2', tone: btone, dashed: bad, off: -2.0),
          bond('d1b', at, 'O1', 'O2', tone: btone, dashed: bad, off: 2.0),
          bond('d2a', at, 'O3', 'O4', tone: btone, dashed: bad, off: -2.0),
          bond('d2b', at, 'O3', 'O4', tone: btone, dashed: bad, off: 2.0),
          Label('lab_ch4', P(34, 92), 'CH4'),
          Label('lab_o2a', P(104, 10), 'O2'),
          Label('lab_o2b', P(104, 90), 'O2'),
          Label('lab_plus', P(72, 50), '+'),
        ],
        if (products) ...[
          bond('f1a', at, 'O1', 'C', tone: 'good', off: -2.0),
          bond('f1b', at, 'O1', 'C', tone: 'good', off: 2.0),
          bond('f2a', at, 'C', 'O2', tone: 'good', off: -2.0),
          bond('f2b', at, 'C', 'O2', tone: 'good', off: 2.0),
          bond('w1a', at, 'O3', 'H1', tone: 'good'),
          bond('w1b', at, 'O3', 'H2', tone: 'good'),
          bond('w2a', at, 'O4', 'H3', tone: 'good'),
          bond('w2b', at, 'O4', 'H4', tone: 'good'),
          Label('lab_co2', P(50, 14), 'CO2', tone: 'good'),
          Label('lab_h2o1', P(30, 58), 'H2O', tone: 'good'),
          Label('lab_h2o2', P(110, 58), 'H2O', tone: 'good'),
        ],
      ]),
    ],
    values: [
      Value('Molecules', molecules),
      Value('Atoms', 9),
    ],
  );
}