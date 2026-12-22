import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Burning methane',
  steps: ['Reactants', 'Bonds break', 'Atoms regroup', 'Products'],
  look: 'lab',
);

Scene frame(Frame f) {
  final s = f.step;
  final before = {
    'C': P(-6, 0), 'H1': P(-6.9, -0.9), 'H2': P(-5.1, -0.9), 'H3': P(-6.9, 0.9), 'H4': P(-5.1, 0.9),
    'O1': P(-2.6, -1.2), 'O2': P(-1.6, -1.2), 'O3': P(-2.6, 1.2), 'O4': P(-1.6, 1.2),
  };
  final after = {
    'C': P(4, -1.2), 'O1': P(2.8, -1.2), 'O2': P(5.2, -1.2),
    'O3': P(7.6, -2.2), 'H1': P(6.9, -1.4), 'H2': P(8.3, -1.4),
    'O4': P(7.6, 1.4), 'H3': P(6.9, 2.2), 'H4': P(8.3, 2.2),
  };
  final pos = s >= 2 ? after : before;
  final oldPairs = [['C', 'H1'], ['C', 'H2'], ['C', 'H3'], ['C', 'H4'], ['O1', 'O2'], ['O3', 'O4']];
  final newPairs = [['C', 'O1'], ['C', 'O2'], ['O3', 'H1'], ['O3', 'H2'], ['O4', 'H3'], ['O4', 'H4']];

  final links = <Link>[
    if (s < 2)
      for (var i = 0; i < oldPairs.length; i++)
        Link(oldPairs[i][0], oldPairs[i][1],
            style: s == 1 ? 'dashed' : (i < 4 ? 'bond' : 'double'),
            tone: s == 1 ? 'bad' : 'muted'),
    if (s >= 2)
      for (final p in newPairs)
        Link(p[0], p[1], style: p[0] == 'C' ? 'double' : 'bond', tone: 'good'),
  ];

  final things = <Thing>[
    for (final id in pos.keys) Atom(id, id[0], at: pos[id]!),
    if (s == 0) Node('m1', 'CH4', at: P(-6, -2.6), tone: 'muted'),
    if (s == 0) Node('m2', '2 O2', at: P(-2.1, -2.6), tone: 'muted'),
    if (s == 3) Node('p1', 'CO2', at: P(4, -2.6), tone: 'muted'),
    if (s == 3) Node('p2', 'H2O', at: P(9.6, -2.2), tone: 'muted'),
    if (s == 3) Node('p3', 'H2O', at: P(9.6, 1.4), tone: 'muted'),
  ];

  return Scene(
    caption: [
      'Methane (CH4) and two oxygen molecules (O2) are the reactants.',
      'Heat breaks the C-H bonds and the O=O bonds: six bonds in all.',
      'The freed atoms regroup: carbon bonds to two oxygens, and each remaining oxygen bonds to two hydrogens.',
      'Products: one carbon dioxide (CO2) and two water molecules (H2O). Six bonds formed, matching the six broken.',
    ][s],
    parts: [Diagram(things: things, links: links)],
    values: [
      Value('Bonds broken', [0, 6, 6, 6][s]),
      Value('Bonds formed', [0, 0, 6, 6][s]),
    ],
  );
}