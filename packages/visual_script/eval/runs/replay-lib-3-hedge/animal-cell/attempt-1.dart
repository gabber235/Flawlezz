import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Parts of an animal cell',
  steps: ['The membrane', 'Nucleus', 'Mitochondria', 'Endoplasmic reticulum', 'Golgi apparatus'],
  look: 'body',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';
  return Scene(
    caption: [
      'The cell membrane is a thin layer that encloses the cell and controls what passes in and out.',
      'The nucleus holds the DNA and directs the cell\'s activities.',
      'Mitochondria release energy from food and supply the cell with ATP.',
      'The endoplasmic reticulum is a folded network that builds proteins and lipids.',
      'The Golgi apparatus sorts, packages and ships proteins out of the cell.',
    ][f.step],
    parts: [
      Diagram(things: [
        Blob('cell', label: 'Cell membrane', at: P(3, 2), w: 7.4, h: 4.6, tone: hi(0)),
        Prop('nuc', 'nucleus', label: 'Nucleus', at: P(2.2, 2), size: 1.5, tone: hi(1)),
        Prop('mito', 'mitochondrion', label: 'Mitochondrion', at: P(4.8, 1.2), tone: hi(2)),
        Node('er', 'Endoplasmic reticulum', at: P(4.4, 3.2), shape: 'pill', tone: hi(3)),
        Prop('golgi', 'golgi', label: 'Golgi apparatus', at: P(5.9, 2.4), tone: hi(4)),
      ]),
    ],
    values: [Value('Parts shown', f.step + 1)],
  );
}