import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Burning methane',
  steps: ['Reactants', 'Bonds break', 'Products'],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;
  final pos = s < 2
      ? <String, P>{
          'c': P(0, 0.5), 'h1': P(-0.8, -0.3), 'h2': P(0.8, -0.3),
          'h3': P(-0.8, 1.3), 'h4': P(0.8, 1.3),
          'o1': P(2.4, 0.2), 'o2': P(3.4, 0.2),
          'o3': P(2.4, 1.8), 'o4': P(3.4, 1.8),
        }
      : <String, P>{
          'o1': P(0, 0), 'c': P(1, 0), 'o2': P(2, 0),
          'o3': P(0.4, 2.2), 'h1': P(-0.3, 2.8), 'h2': P(1.1, 2.8),
          'o4': P(2.6, 2.2), 'h3': P(1.9, 2.8), 'h4': P(3.3, 2.8),
        };

  final tone = s == 1 ? 'accent' : (s == 2 ? 'good' : 'main');
  Atom atom(String id, String sym) => Atom(id, sym, at: pos[id]!, tone: tone);

  final breaking = s == 1;
  Link bond(String a, String b, String style) => Link(
        a,
        b,
        style: breaking ? 'dashed' : style,
        tone: breaking ? 'bad' : 'muted',
      );

  final links = s < 2
      ? [
          bond('c', 'h1', 'bond'),
          bond('c', 'h2', 'bond'),
          bond('c', 'h3', 'bond'),
          bond('c', 'h4', 'bond'),
          bond('o1', 'o2', 'double'),
          bond('o3', 'o4', 'double'),
        ]
      : [
          Link('o1', 'c', style: 'double'),
          Link('c', 'o2', style: 'double'),
          Link('o3', 'h1', style: 'bond'),
          Link('o3', 'h2', style: 'bond'),
          Link('o4', 'h3', style: 'bond'),
          Link('o4', 'h4', style: 'bond'),
        ];

  final captions = [
    'Methane (CH4) and two oxygen molecules (O2) before reacting.',
    'Bonds break: each C–H and O=O bond is pulled apart, freeing the atoms.',
    'Atoms regroup into carbon dioxide (CO2) and two water molecules (H2O). No atoms were lost.',
  ];

  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: [
          atom('c', 'C'),
          atom('h1', 'H'),
          atom('h2', 'H'),
          atom('h3', 'H'),
          atom('h4', 'H'),
          atom('o1', 'O'),
          atom('o2', 'O'),
          atom('o3', 'O'),
          atom('o4', 'O'),
        ],
        links: links,
      ),
    ],
    values: [Value('Atoms', 9)],
  );
}