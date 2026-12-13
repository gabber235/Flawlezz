import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Parts of an animal cell',
  steps: ['Cell membrane', 'Nucleus', 'Mitochondria', 'Endoplasmic reticulum', 'Golgi apparatus'],
  look: 'body',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';
  return Scene(
    caption: [
      'The cell membrane is a thin layer that encloses the cell and controls what passes in and out.',
      'The nucleus holds the cell\'s DNA and directs its activity.',
      'Mitochondria release energy from food, supplying the cell with fuel.',
      'The endoplasmic reticulum is a network of folded membranes that builds proteins and lipids.',
      'The Golgi apparatus sorts, packs and ships proteins out of the cell.',
    ][f.step],
    parts: [
      Diagram(things: [
        Blob('cell', label: 'Cell membrane', at: P(3, 2), w: 7.4, h: 4.6, tone: f.step == 0 ? 'accent' : 'other'),
        Prop('nuc', 'nucleus', label: 'Nucleus', at: P(2.0, 2.0), size: 1.7, tone: hi(1)),
        Prop('mito', 'mitochondrion', label: 'Mitochondria', at: P(4.2, 0.9), tone: hi(2)),
        Node('er', 'Endoplasmic reticulum', at: P(3.6, 3.4), shape: 'round', tone: hi(3)),
        Prop('golgi', 'golgi', label: 'Golgi apparatus', at: P(5.6, 2.4), tone: hi(4)),
      ]),
    ],
    values: [
      if (f.step == 0) Value('Role', 'Boundary'),
      if (f.step == 1) Value('Role', 'Control centre'),
      if (f.step == 2) Value('Role', 'Energy'),
      if (f.step == 3) Value('Role', 'Protein making'),
      if (f.step == 4) Value('Role', 'Packing'),
    ],
  );
}