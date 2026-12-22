import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Burning methane',
  steps: ['Reactants', 'Bonds break', 'Atoms rearrange', 'Products'],
  look: 'lab',
);

const ids = ['c', 'h1', 'h2', 'h3', 'h4', 'o1', 'o2', 'o3', 'o4'];
const symbols = ['C', 'H', 'H', 'H', 'H', 'O', 'O', 'O', 'O'];

// Start: CH4 on the left, two O2 molecules on the right.
final reactPos = [
  P(1, 2), P(0, 1.2), P(2, 1.2), P(0, 2.8), P(2, 2.8),
  P(3.6, 1.2), P(4.6, 1.2), P(3.6, 2.8), P(4.6, 2.8),
];

// End: O=C=O in the middle row, one water above and one below.
final prodPos = [
  P(2.5, 2), P(1.7, 0), P(3.3, 0), P(1.7, 4), P(3.3, 4),
  P(1, 2), P(2.5, 0.6), P(4, 2), P(2.5, 3.4),
];

List<Link> newBonds(String tone) => <Link>[
  Link('c', 'o1', style: 'double', tone: tone),
  Link('c', 'o3', style: 'double', tone: tone),
  Link('o2', 'h1', style: 'bond', tone: tone),
  Link('o2', 'h2', style: 'bond', tone: tone),
  Link('o4', 'h3', style: 'bond', tone: tone),
  Link('o4', 'h4', style: 'bond', tone: tone),
];

Scene frame(Frame f) {
  final s = f.step;
  final pos = s < 2 ? reactPos : prodPos;

  final things = <Thing>[
    for (var i = 0; i < ids.length; i++)
      Atom(ids[i], symbols[i], at: pos[i], tone: s == 3 ? 'good' : 'main'),
  ];

  final List<Link> links;
  if (s < 2) {
    final broken = s == 1;
    links = <Link>[
      for (final h in ['h1', 'h2', 'h3', 'h4'])
        Link('c', h, style: broken ? 'dashed' : 'bond', tone: broken ? 'bad' : 'main'),
      Link('o1', 'o2', style: broken ? 'dashed' : 'double', tone: broken ? 'bad' : 'main'),
      Link('o3', 'o4', style: broken ? 'dashed' : 'double', tone: broken ? 'bad' : 'main'),
    ];
  } else if (s == 2) {
    links = newBonds('accent');
  } else {
    links = newBonds('good');
  }

  return Scene(
    caption: [
      'Methane (CH4) and two oxygen molecules (O2) start apart.',
      'Bonds break: the C-H bonds and the O=O bonds come apart.',
      'Atoms regroup into new bonds: C=O and O-H form.',
      'One CO2 and two H2O: 1 C, 4 H and 4 O on both sides.',
    ][s],
    parts: [Diagram(things: things, links: links)],
  );
}