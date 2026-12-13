import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Parts of an animal cell',
  steps: ['Membrane', 'Nucleus', 'Mitochondria', 'Endoplasmic reticulum', 'Golgi apparatus'],
  look: 'body',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';

  const captions = [
    'The cell membrane is a flexible layer that encloses the cell and controls what passes in and out.',
    'The nucleus holds the cell\'s DNA and directs its activity.',
    'Mitochondria release energy from food, supplying power to the cell.',
    'The endoplasmic reticulum is a network of folded membranes that makes proteins and lipids.',
    'The Golgi apparatus sorts, packages and ships proteins to where they are needed.',
  ];
  const names = [
    'Cell membrane',
    'Nucleus',
    'Mitochondrion',
    'Endoplasmic reticulum',
    'Golgi apparatus',
  ];

  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(things: [
        Blob('cell', label: 'Cell membrane', at: P(3, 2), w: 7, h: 4.4,
            tone: f.step == 0 ? 'accent' : 'other'),
        Prop('nuc', 'nucleus', label: 'Nucleus', at: P(2, 2), size: 1.6, tone: hi(1)),
        Prop('mito', 'mitochondrion', label: 'Mitochondrion', at: P(4.8, 1.3), tone: hi(2)),
        Node('er', 'Endoplasmic reticulum', at: P(4.4, 2.9), shape: 'pill', tone: hi(3)),
        Prop('golgi', 'golgi', label: 'Golgi apparatus', at: P(5.8, 3.2), tone: hi(4)),
      ]),
    ],
    values: [Value('Part', names[f.step])],
  );
}