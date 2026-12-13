import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Burning methane',
  steps: ['Before', 'Bonds break', 'Atoms regroup', 'After'],
  look: 'lab',
);

Scene frame(Frame f) {
  final s = f.step;
  // Atom positions per step. Ids stay the same, so atoms glide between steps.
  final pos = <Map<String, P>>[
    {
      'c': P(1.5, 2), 'h1': P(0.5, 1), 'h2': P(2.5, 1), 'h3': P(0.5, 3), 'h4': P(2.5, 3),
      'o1': P(4.5, 1.2), 'o2': P(5.5, 1.2), 'o3': P(4.5, 2.8), 'o4': P(5.5, 2.8),
    },
    {
      'c': P(1.5, 2), 'h1': P(0.2, 0.5), 'h2': P(2.8, 0.5), 'h3': P(0.2, 3.5), 'h4': P(2.8, 3.5),
      'o1': P(3.9, 1.2), 'o2': P(5.6, 1.2), 'o3': P(3.9, 2.8), 'o4': P(5.6, 2.8),
    },
    {
      'o1': P(1, 2), 'c': P(2.4, 2), 'o2': P(3.8, 2),
      'o3': P(5, 0.8), 'h1': P(5.9, 0.2), 'h2': P(5.9, 1.4),
      'o4': P(5, 3.2), 'h3': P(5.9, 2.6), 'h4': P(5.9, 3.8),
    },
  ];
  final q = pos[s < 2 ? s : 2];

  final things = <Thing>[
    for (final e in q.entries)
      Atom(
        e.key,
        e.key.startsWith('c') ? 'C' : e.key.startsWith('h') ? 'H' : 'O',
        at: e.value,
        tone: s == 3 ? 'good' : 'main',
      ),
  ];

  final bondStyle = s == 1 ? 'dashed' : 'bond';
  final bondTone = s == 1 ? 'accent' : 'muted';
  final links = <Link>[];
  if (s < 2) {
    links.addAll([
      for (final h in ['h1', 'h2', 'h3', 'h4'])
        Link('c', h, style: bondStyle, tone: bondTone),
      Link('o1', 'o2', style: s == 1 ? 'dashed' : 'double', tone: bondTone),
      Link('o3', 'o4', style: s == 1 ? 'dashed' : 'double', tone: bondTone),
    ]);
  } else {
    links.addAll([
      Link('o1', 'c', style: 'double', tone: s == 2 ? 'accent' : 'muted'),
      Link('c', 'o2', style: 'double', tone: s == 2 ? 'accent' : 'muted'),
      Link('o3', 'h1', style: 'bond', tone: s == 2 ? 'accent' : 'muted'),
      Link('o3', 'h2', style: 'bond', tone: s == 2 ? 'accent' : 'muted'),
      Link('o4', 'h3', style: 'bond', tone: s == 2 ? 'accent' : 'muted'),
      Link('o4', 'h4', style: 'bond', tone: s == 2 ? 'accent' : 'muted'),
    ]);
  }

  return Scene(
    caption: [
      'Methane and two oxygen molecules react when they burn.',
      'The C-H and O=O bonds stretch and break.',
      'Carbon and oxygen rearrange into CO2, and hydrogen and oxygen form water.',
      'Products: one CO2 and two H2O, with the same atoms as before.',
    ][s],
    parts: [
      Diagram(things: things, links: links),
    ],
    values: [
      Value('Molecules', ['CH4 + 2 O2', 'Bonds breaking', 'Regrouping', 'CO2 + 2 H2O'][s]),
    ],
  );
}