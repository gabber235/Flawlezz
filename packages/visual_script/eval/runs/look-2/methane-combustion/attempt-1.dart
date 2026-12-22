import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Burning methane',
  steps: ['Before', 'Bonds break', 'Atoms rearrange'],
  look: 'lab',
);

Scene frame(Frame f) {
  final s = f.step;
  const els = {
    'c': 'C', 'h1': 'H', 'h2': 'H', 'h3': 'H', 'h4': 'H',
    'o1': 'O', 'o2': 'O', 'o3': 'O', 'o4': 'O',
  };
  final before = {
    'c': P(1.5, 2), 'h1': P(0.5, 1), 'h2': P(2.5, 1), 'h3': P(0.5, 3), 'h4': P(2.5, 3),
    'o1': P(4.5, 1), 'o2': P(5.5, 1), 'o3': P(4.5, 3), 'o4': P(5.5, 3),
  };
  final after = {
    'o1': P(0.5, 2), 'c': P(1.5, 2), 'o2': P(2.5, 2),
    'o3': P(5, 1), 'h1': P(4, 1.6), 'h2': P(6, 1.6),
    'o4': P(5, 3), 'h3': P(4, 2.4), 'h4': P(6, 2.4),
  };
  final pos = s == 2 ? after : before;
  final tone = s == 0 ? 'main' : (s == 1 ? 'accent' : 'good');

  final links = s < 2
      ? <Link>[
          for (final h in ['h1', 'h2', 'h3', 'h4'])
            Link('c', h, style: s == 1 ? 'dashed' : 'bond', tone: s == 1 ? 'bad' : 'muted'),
          Link('o1', 'o2', style: s == 1 ? 'dashed' : 'double', tone: s == 1 ? 'bad' : 'muted'),
          Link('o3', 'o4', style: s == 1 ? 'dashed' : 'double', tone: s == 1 ? 'bad' : 'muted'),
        ]
      : <Link>[
          Link('o1', 'c', style: 'double', tone: 'good'),
          Link('c', 'o2', style: 'double', tone: 'good'),
          Link('o3', 'h1', style: 'bond', tone: 'good'),
          Link('o3', 'h2', style: 'bond', tone: 'good'),
          Link('o4', 'h3', style: 'bond', tone: 'good'),
          Link('o4', 'h4', style: 'bond', tone: 'good'),
        ];

  return Scene(
    caption: [
      'One methane and two oxygen molecules, before reacting.',
      'The C-H and O=O bonds break, which takes in energy.',
      'New C=O and O-H bonds form into one CO2 and two H2O, releasing more energy than was taken in.',
    ][s],
    parts: [
      Diagram(
        things: [
          for (final e in els.entries)
            Atom(e.key, e.value, at: pos[e.key]!, tone: tone),
        ],
        links: links,
      ),
    ],
    values: [
      Value('Bonds broken', s == 0 ? 'none yet' : '4 C-H, 2 O=O'),
      Value('Bonds formed', s == 2 ? '2 C=O, 4 O-H' : 'none yet'),
    ],
  );
}