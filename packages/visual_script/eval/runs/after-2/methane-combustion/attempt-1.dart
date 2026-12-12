import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Burning methane',
  steps: ['Reactants', 'Bonds break', 'Products form'],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;
  final caption = [
    'Methane (CH4) and two oxygen molecules (O2) start apart.',
    'The C-H and O=O bonds break, leaving loose atoms.',
    'The atoms regroup into one CO2 and two H2O molecules.',
  ][s];

  final reactants = <String, P>{
    'c': P(0.8, 1.5), 'h1': P(0, 0.8), 'h2': P(1.6, 0.8), 'h3': P(0, 2.2),
    'h4': P(1.6, 2.2), 'o1': P(3, 1.5), 'o2': P(3.8, 1.5), 'o3': P(3, 3),
    'o4': P(3.8, 3),
  };
  final broken = <String, P>{
    'c': P(0.8, 1.5), 'h1': P(-0.6, 0), 'h2': P(2.2, 0), 'h3': P(-0.6, 3),
    'h4': P(2.2, 3), 'o1': P(3.4, 0.4), 'o2': P(4.4, 0.4), 'o3': P(3.4, 3.1),
    'o4': P(4.4, 3.1),
  };
  final products = <String, P>{
    'c': P(3, 1), 'o1': P(2, 1), 'o2': P(4, 1), 'o3': P(1.2, 2.6),
    'h1': P(0.4, 3.3), 'h2': P(2, 3.3), 'o4': P(4.8, 2.6), 'h3': P(4, 3.3),
    'h4': P(5.6, 3.3),
  };
  final pos = s == 0 ? reactants : (s == 1 ? broken : products);

  final things = <Thing>[
    for (final id in ['c', 'h1', 'h2', 'h3', 'h4', 'o1', 'o2', 'o3', 'o4'])
      Atom(
        id,
        {'c': 'C', 'h': 'H', 'o': 'O'}[id[0]]!,
        at: pos[id]!,
        tone: s == 1 ? 'accent' : (s == 2 ? 'good' : 'main'),
      ),
  ];

  final links = <Link>[];
  if (s == 0) {
    links.addAll([
      Link('c', 'h1', style: 'bond', tone: 'accent'),
      Link('c', 'h2', style: 'bond', tone: 'accent'),
      Link('c', 'h3', style: 'bond', tone: 'accent'),
      Link('c', 'h4', style: 'bond', tone: 'accent'),
      Link('o1', 'o2', style: 'double', tone: 'accent'),
      Link('o3', 'o4', style: 'double', tone: 'accent'),
    ]);
  } else if (s == 2) {
    links.addAll([
      Link('c', 'o1', style: 'double', tone: 'good'),
      Link('c', 'o2', style: 'double', tone: 'good'),
      Link('o3', 'h1', style: 'bond', tone: 'good'),
      Link('o3', 'h2', style: 'bond', tone: 'good'),
      Link('o4', 'h3', style: 'bond', tone: 'good'),
      Link('o4', 'h4', style: 'bond', tone: 'good'),
    ]);
  }

  return Scene(
    caption: caption,
    parts: [Diagram(things: things, links: links)],
    values: [
      Value('Bonds broken', s >= 1 ? 6 : 0),
      Value('Bonds formed', s == 2 ? 8 : 0),
    ],
  );
}