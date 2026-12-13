import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Burning methane',
  steps: ['Reactants', 'Bonds break', 'Products'],
  look: 'lab',
);

Scene frame(Frame f) {
  final product = f.step == 2;
  final broken = f.step == 1;
  // id: (symbol, position as reactants, position as products)
  final data = <String, (String, P, P)>{
    'c': ('C', P(1, 2), P(1.2, 2)),
    'h1': ('H', P(0, 1), P(3.2, 0)),
    'h2': ('H', P(2, 1), P(4.8, 0)),
    'h3': ('H', P(0, 3), P(3.2, 4)),
    'h4': ('H', P(2, 3), P(4.8, 4)),
    'a1': ('O', P(4, 1), P(0, 2)),
    'a2': ('O', P(5, 1), P(4, 0.6)),
    'b1': ('O', P(4, 3), P(2.4, 2)),
    'b2': ('O', P(5, 3), P(4, 3.4)),
  };

  final links = <Link>[];
  if (!product) {
    for (final h in ['h1', 'h2', 'h3', 'h4']) {
      links.add(Link('c', h,
          style: broken ? 'dashed' : 'bond',
          tone: broken ? 'bad' : 'main'));
    }
    for (final p in [['a1', 'a2'], ['b1', 'b2']]) {
      links.add(Link(p[0], p[1],
          style: broken ? 'dashed' : 'double',
          tone: broken ? 'bad' : 'main'));
    }
  } else {
    links.add(Link('a1', 'c', style: 'double'));
    links.add(Link('c', 'b1', style: 'double'));
    links.add(Link('a2', 'h1', style: 'bond'));
    links.add(Link('a2', 'h2', style: 'bond'));
    links.add(Link('b2', 'h3', style: 'bond'));
    links.add(Link('b2', 'h4', style: 'bond'));
  }

  return Scene(
    caption: [
      'Methane (CH4) and two oxygen molecules (O2) sit side by side.',
      'Heat breaks the C-H and O=O bonds, so the atoms are free to move.',
      'The atoms regroup into one carbon dioxide (CO2) and two water (H2O) molecules.',
    ][f.step],
    parts: [
      Diagram(
        things: [
          for (final e in data.entries)
            Atom(e.key, e.value.$1,
                at: product ? e.value.$3 : e.value.$2,
                tone: broken ? 'accent' : 'main'),
        ],
        links: links,
      ),
    ],
    values: [
      Value('Bonds broken', broken ? 6 : 0),
      Value('Bonds formed', product ? 6 : 0),
    ],
  );
}