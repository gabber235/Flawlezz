import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Parts of an animal cell',
  steps: [
    'Whole cell',
    'Membrane',
    'Nucleus',
    'Mitochondria',
    'Endoplasmic reticulum',
    'Golgi apparatus',
  ],
);

Scene frame(Frame f) {
  final s = f.step;

  String tone(int part) => s == 0 ? 'main' : (s == part ? 'accent' : 'muted');

  final shapes = <Shape>[
    Circle('membrane', P(62, 50), 38, tone: tone(1), fill: false),
    Circle('nucleus', P(58, 46), 12, tone: tone(2), fill: false),
    Rect('mito', P(70, 60), 14, 8, tone: tone(3), fill: false),
    Poly(
      'er',
      <P>[P(32, 54), P(38, 60), P(32, 66), P(40, 72), P(42, 78)],
      tone: tone(4),
    ),
    Seg('golgi1', P(52, 18), P(70, 18), tone: tone(5)),
    Seg('golgi2', P(54, 22), P(72, 22), tone: tone(5)),
    Seg('golgi3', P(56, 26), P(74, 26), tone: tone(5)),
    Circle('vesicle', P(80, 26), 2.5, tone: tone(5)),
  ];

  final from = <P>[
    P(0, 0),
    P(89, 23),
    P(70, 46),
    P(84, 64),
    P(40, 74),
    P(74, 26),
  ];
  final to = <P>[
    P(0, 0),
    P(102, 10),
    P(102, 36),
    P(102, 60),
    P(20, 80),
    P(102, 22),
  ];
  final labelAt = <P>[
    P(0, 0),
    P(130, 10),
    P(130, 36),
    P(130, 60),
    P(12, 80),
    P(130, 22),
  ];
  final labels = <String>['', 'Membrane', 'Nucleus', 'Mitochondria', 'ER', 'Golgi'];
  final captions = <String>[
    'An animal cell is made of several parts. Each one has a specific job.',
    'The membrane is a thin layer that encloses the cell. It controls what passes in and out.',
    "The nucleus holds the cell's DNA. It directs the cell's activities.",
    'Mitochondria release energy from food. This energy powers the cell.',
    'The endoplasmic reticulum is a network of folded membranes. It helps make and transport proteins and lipids.',
    'The Golgi apparatus is a stack of flattened sacs. It sorts, modifies and packages molecules for transport.',
  ];

  if (s > 0) {
    shapes.add(Seg('leader', from[s], to[s], tone: 'accent', dashed: true));
    shapes.add(Label('name', labelAt[s], labels[s], tone: 'accent'));
  }

  return Scene(
    caption: captions[s],
    parts: [Sketch(shapes)],
  );
}