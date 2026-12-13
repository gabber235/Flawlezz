import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Burning methane',
  steps: ['Before', 'Bonds break', 'Atoms regroup'],
  look: 'lab',
);

Scene frame(Frame f) {
  final s = f.step;
  final before = <String, P>{
    'c': P(-5, 0), 'h1': P(-5, -1), 'h2': P(-5, 1), 'h3': P(-6, 0), 'h4': P(-4, 0),
    'o1': P(-1, -1), 'o2': P(0, -1), 'o3': P(-1, 1), 'o4': P(0, 1),
  };
  final after = <String, P>{
    'c': P(2, 0), 'o1': P(1, 0), 'o2': P(3, 0),
    'o3': P(5, -1.5), 'h1': P(4.2, -2.2), 'h2': P(5.8, -2.2),
    'o4': P(5, 1.5), 'h3': P(4.2, 2.2), 'h4': P(5.8, 2.2),
  };
  const symbols = {'c': 'C', 'h1': 'H', 'h2': 'H', 'h3': 'H', 'h4': 'H', 'o1': 'O', 'o2': 'O', 'o3': 'O', 'o4': 'O'};
  final pos = s == 2 ? after : before;

  final things = <Thing>[
    for (final e in pos.entries)
      Atom(e.key, symbols[e.key]!, at: e.value, tone: s == 1 ? 'accent' : 'main'),
    Prop('spark', 'flame', label: 'Spark', at: P(0, -2.6), size: 0.9),
  ];

  final links = <Link>[];
  if (s < 2) {
    final breaking = s == 1;
    for (final h in ['h1', 'h2', 'h3', 'h4']) {
      links.add(Link('c', h, style: breaking ? 'dashed' : 'bond', tone: breaking ? 'bad' : 'muted'));
    }
    links.add(Link('o1', 'o2', style: breaking ? 'dashed' : 'double', tone: breaking ? 'bad' : 'muted'));
    links.add(Link('o3', 'o4', style: breaking ? 'dashed' : 'double', tone: breaking ? 'bad' : 'muted'));
  } else {
    links.add(Link('c', 'o1', style: 'double', tone: 'good'));
    links.add(Link('c', 'o2', style: 'double', tone: 'good'));
    for (final p in [['o3', 'h1'], ['o3', 'h2'], ['o4', 'h3'], ['o4', 'h4']]) {
      links.add(Link(p[0], p[1], style: 'bond', tone: 'good'));
    }
  }

  return Scene(
    caption: [
      'One methane and two oxygen molecules are the reactants.',
      'Bonds in methane and oxygen break, freeing the atoms.',
      'The same atoms form one carbon dioxide and two water molecules.',
    ][s],
    parts: [Diagram(things: things, links: links)],
    values: [
      Value('Atoms in', 9),
      Value('Atoms out', 9),
      Value('Bonds', ['Intact', 'Breaking', 'Forming'][s]),
    ],
  );
}