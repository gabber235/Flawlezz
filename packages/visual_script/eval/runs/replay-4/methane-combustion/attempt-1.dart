import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Burning methane',
  steps: ['Before', 'Bonds break', 'Atoms rearrange'],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;
  final products = s == 2;
  final breaking = s == 1;

  final before = <String, P>{
    'c': P(1.0, 1.0),
    'h1': P(0.0, 1.0),
    'h2': P(2.0, 1.0),
    'h3': P(1.0, 0.0),
    'h4': P(1.0, 2.0),
    'o1': P(3.5, 0.6),
    'o2': P(4.5, 0.6),
    'o3': P(3.5, 2.4),
    'o4': P(4.5, 2.4),
  };
  final after = <String, P>{
    'c': P(1.0, 1.0),
    'o1': P(0.0, 1.0),
    'o2': P(2.0, 1.0),
    'o3': P(0.5, 2.8),
    'h1': P(-0.2, 3.6),
    'h2': P(1.2, 3.6),
    'o4': P(3.5, 2.8),
    'h3': P(2.8, 3.6),
    'h4': P(4.2, 3.6),
  };

  final pos = products ? after : before;
  final symbols = {
    'c': 'C',
    'h1': 'H', 'h2': 'H', 'h3': 'H', 'h4': 'H',
    'o1': 'O', 'o2': 'O', 'o3': 'O', 'o4': 'O',
  };
  final atomTone = s == 0 ? 'main' : (breaking ? 'accent' : 'good');

  final links = <Link>[
    if (!products) ...[
      for (final h in ['h1', 'h2', 'h3', 'h4'])
        Link('c', h,
            style: breaking ? 'dashed' : 'bond',
            tone: breaking ? 'bad' : 'muted'),
      Link('o1', 'o2',
          style: breaking ? 'dashed' : 'double',
          tone: breaking ? 'bad' : 'muted'),
      Link('o3', 'o4',
          style: breaking ? 'dashed' : 'double',
          tone: breaking ? 'bad' : 'muted'),
    ],
    if (products) ...[
      Link('c', 'o1', style: 'double', tone: 'good'),
      Link('c', 'o2', style: 'double', tone: 'good'),
      Link('o3', 'h1', style: 'bond', tone: 'good'),
      Link('o3', 'h2', style: 'bond', tone: 'good'),
      Link('o4', 'h3', style: 'bond', tone: 'good'),
      Link('o4', 'h4', style: 'bond', tone: 'good'),
    ],
  ];

  final caption = [
    'One methane and two oxygen molecules: four C-H bonds and two O=O bonds.',
    'Heat energy breaks the C-H and O=O bonds, freeing the atoms.',
    'The atoms regroup into one CO2 and two H2O, with 8 bonds formed.',
  ][s];

  return Scene(
    caption: caption,
    parts: [
      Diagram(
        things: [
          for (final e in symbols.entries)
            Atom(e.key, e.value, at: pos[e.key]!, tone: atomTone),
        ],
        links: links,
      ),
    ],
    values: [
      Value('Bonds broken', s >= 1 ? 8 : 0),
      Value('Bonds formed', products ? 8 : 0),
    ],
  );
}