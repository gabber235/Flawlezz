import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Burning methane',
  steps: ['Reactants', 'Bonds break', 'Atoms regroup', 'Products'],
  look: 'lab',
);

const symbols = <String, String>{
  'c': 'C', 'h1': 'H', 'h2': 'H', 'h3': 'H', 'h4': 'H',
  'o1': 'O', 'o2': 'O', 'o3': 'O', 'o4': 'O',
};

// Where each atom sits before the reaction (CH4 and two O2).
const start = <String, List<double>>{
  'c': [1.0, 2.0], 'h1': [0.2, 1.2], 'h2': [0.2, 2.8], 'h3': [1.8, 3.0], 'h4': [1.8, 1.0],
  'o1': [3.2, 2.0], 'o2': [4.2, 2.0], 'o3': [5.8, 2.0], 'o4': [6.8, 2.0],
};

// Where each atom sits after the reaction (one CO2 and two H2O).
const end = <String, List<double>>{
  'c': [4.2, 2.0], 'o1': [3.2, 2.0], 'o2': [5.2, 2.0],
  'o3': [7.6, 1.0], 'h1': [6.9, 0.3], 'h2': [8.3, 0.3],
  'o4': [7.6, 3.0], 'h3': [6.9, 3.7], 'h4': [8.3, 3.7],
};

Scene frame(Frame f) {
  final s = f.step;
  final pos = s < 2 ? start : end;
  final broken = s == 1;

  final atoms = <Atom>[
    for (final e in symbols.entries)
      Atom(e.key, e.value,
          at: P(pos[e.key]![0], pos[e.key]![1]),
          tone: s == 1 && e.key != 'c' ? 'accent' : 'main'),
  ];

  final List<Link> links = s < 2
      ? [
          for (final h in ['h1', 'h2', 'h3', 'h4'])
            Link('c', h, style: broken ? 'dashed' : 'bond', tone: broken ? 'bad' : 'main'),
          Link('o1', 'o2', style: broken ? 'dashed' : 'double', tone: broken ? 'bad' : 'main'),
          Link('o3', 'o4', style: broken ? 'dashed' : 'double', tone: broken ? 'bad' : 'main'),
        ]
      : s == 3
          ? [
              Link('c', 'o1', style: 'double', tone: 'good'),
              Link('c', 'o2', style: 'double', tone: 'good'),
              Link('o3', 'h1', style: 'bond', tone: 'good'),
              Link('o3', 'h2', style: 'bond', tone: 'good'),
              Link('o4', 'h3', style: 'bond', tone: 'good'),
              Link('o4', 'h4', style: 'bond', tone: 'good'),
            ]
          : <Link>[];

  return Scene(
    caption: [
      'One methane and two oxygen molecules: nine atoms in all.',
      'Heat from the spark breaks the C-H and O=O bonds.',
      'The free atoms regroup. None are lost.',
      'One carbon dioxide and two water molecules form, releasing energy as heat.',
    ][s],
    parts: [Diagram(things: atoms, links: links)],
    values: [
      Value('Atoms', 9),
      Value('Bonds', ['4 C-H, 2 O=O', 'breaking', 'none formed yet', '2 C=O, 4 O-H'][s]),
    ],
  );
}