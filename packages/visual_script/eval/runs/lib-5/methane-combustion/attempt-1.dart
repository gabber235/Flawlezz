import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Burning methane',
  steps: ['Reactants', 'Bonds break', 'Atoms rearrange', 'Products'],
  look: 'lab',
);

Scene frame(Frame f) {
  final s = f.step;
  final react = {
    'c': P(1, 2), 'h1': P(0, 1), 'h2': P(2, 1), 'h3': P(0, 3), 'h4': P(2, 3),
    'o1': P(4, 1), 'o2': P(5, 1), 'o3': P(4, 3), 'o4': P(5, 3),
  };
  final brk = {
    'c': P(1, 2), 'h1': P(0, 0), 'h2': P(2, 0), 'h3': P(0, 4), 'h4': P(2, 4),
    'o1': P(3, 1), 'o2': P(4.5, 1), 'o3': P(3, 3), 'o4': P(4.5, 3),
  };
  final prod = {
    'o1': P(0, 2), 'c': P(1.2, 2), 'o2': P(2.4, 2),
    'h1': P(3.2, 0.2), 'o3': P(4, 0), 'h2': P(4.8, 0.2),
    'h3': P(3.2, 3.8), 'o4': P(4, 4), 'h4': P(4.8, 3.8),
  };
  final pos = [react, brk, prod, prod][s];
  const symbols = {'c': 'C', 'h1': 'H', 'h2': 'H', 'h3': 'H', 'h4': 'H',
    'o1': 'O', 'o2': 'O', 'o3': 'O', 'o4': 'O'};

  final atoms = <Thing>[
    for (final id in symbols.keys)
      Atom(id, symbols[id]!, at: pos[id]!, tone: s == 1 ? 'accent' : 'main'),
  ];

  final links = <Link>[];
  if (s == 0) {
    links.addAll([
      for (final h in ['h1', 'h2', 'h3', 'h4']) Link('c', h, style: 'bond'),
      Link('o1', 'o2', style: 'double'),
      Link('o3', 'o4', style: 'double'),
    ]);
  } else if (s >= 2) {
    links.addAll([
      Link('c', 'o1', style: 'double', tone: 'accent'),
      Link('c', 'o2', style: 'double', tone: 'accent'),
      Link('h1', 'o3', style: 'bond'),
      Link('h2', 'o3', style: 'bond'),
      Link('h3', 'o4', style: 'bond'),
      Link('h4', 'o4', style: 'bond'),
    ]);
  }

  return Scene(
    caption: [
      'One methane and two oxygen molecules react when lit.',
      'The C-H and O=O bonds break, freeing the atoms.',
      'The atoms regroup into one carbon dioxide and two water molecules.',
      'CO2 + 2 H2O: the same atoms, now in new molecules.',
    ][s],
    parts: [Diagram(things: atoms, links: links)],
    values: [
      Value('Molecules', ['3', 'breaking', 'forming', '3'][s]),
      Value('Carbon atoms', 1),
      Value('Oxygen atoms', 4),
    ],
  );
}