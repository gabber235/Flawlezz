import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Burning methane',
  steps: ['Reactants', 'Bonds break', 'Atoms regroup', 'Products'],
  look: 'studio',
);

// Atom positions at each stage. Ids stay the same across stages,
// so each atom glides from its old place to its new one.
Map<String, P> stagePositions(int s) {
  if (s == 0) {
    return {
      'C': P(1, 2),
      'H1': P(0, 1),
      'H2': P(2, 1),
      'H3': P(0, 3),
      'H4': P(2, 3),
      'O1': P(4, 1),
      'O2': P(5, 1),
      'O3': P(4, 3),
      'O4': P(5, 3),
    };
  }
  if (s == 1) {
    // Same molecules, with the pieces pulled slightly apart.
    return {
      'C': P(1, 2),
      'H1': P(-0.4, 0.6),
      'H2': P(2.4, 0.6),
      'H3': P(-0.4, 3.4),
      'H4': P(2.4, 3.4),
      'O1': P(3.7, 1),
      'O2': P(5.3, 1),
      'O3': P(3.7, 3),
      'O4': P(5.3, 3),
    };
  }
  // Steps 2 and 3: the final arrangement.
  return {
    'O1': P(6, 2),
    'C': P(7, 2),
    'O2': P(8, 2),
    'O3': P(10, 1),
    'H1': P(9, 0),
    'H2': P(11, 0),
    'O4': P(10, 3),
    'H3': P(9, 4),
    'H4': P(11, 4),
  };
}

List<Link> stageLinks(int s) {
  if (s == 0) {
    return [
      Link('C', 'H1', style: 'bond'),
      Link('C', 'H2', style: 'bond'),
      Link('C', 'H3', style: 'bond'),
      Link('C', 'H4', style: 'bond'),
      Link('O1', 'O2', style: 'double'),
      Link('O3', 'O4', style: 'double'),
    ];
  }
  if (s == 1) {
    // Broken bonds are drawn as dashed red lines.
    return [
      Link('C', 'H1', style: 'dashed', tone: 'bad'),
      Link('C', 'H2', style: 'dashed', tone: 'bad'),
      Link('C', 'H3', style: 'dashed', tone: 'bad'),
      Link('C', 'H4', style: 'dashed', tone: 'bad'),
      Link('O1', 'O2', style: 'dashed', tone: 'bad'),
      Link('O3', 'O4', style: 'dashed', tone: 'bad'),
    ];
  }
  if (s == 2) {
    // Atoms are free, so no bonds exist yet.
    return [];
  }
  return [
    Link('O1', 'C', style: 'double', tone: 'good'),
    Link('C', 'O2', style: 'double', tone: 'good'),
    Link('O3', 'H1', style: 'bond', tone: 'good'),
    Link('O3', 'H2', style: 'bond', tone: 'good'),
    Link('O4', 'H3', style: 'bond', tone: 'good'),
    Link('O4', 'H4', style: 'bond', tone: 'good'),
  ];
}

Scene frame(Frame f) {
  final s = f.step;
  final pos = stagePositions(s);
  final tone = s == 3 ? 'good' : 'main';

  return Scene(
    caption: [
      'Methane (CH4) and two oxygen molecules (O2), with every bond still intact.',
      'The four C-H bonds and the two O=O bonds break. Breaking bonds takes energy, shown as dashed lines.',
      'The free atoms move and regroup. No atom is created or destroyed, so the count of each element stays the same.',
      'Products: one CO2 and two H2O. Forming the new bonds releases more energy than breaking the old ones took, so burning gives off heat.',
    ][s],
    parts: [
      Diagram(
        things: [
          for (final id in pos.keys)
            Atom(id, id.substring(0, 1), at: pos[id]!, tone: tone),
        ],
        links: stageLinks(s),
      ),
    ],
    values: [
      Value('Atoms', 'C1 H4 O4'),
      Value('Bonds broken', s >= 1 ? 6 : 0),
      Value('Bonds formed', s == 3 ? 6 : 0),
    ],
  );
}