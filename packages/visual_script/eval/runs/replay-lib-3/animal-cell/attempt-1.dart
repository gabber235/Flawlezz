import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Parts of an animal cell',
  steps: ['Cell membrane', 'Nucleus', 'Mitochondria', 'Endoplasmic reticulum', 'Golgi apparatus'],
  look: 'body',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';
  final captions = [
    'The cell membrane is a thin outer layer that controls what enters and leaves the cell.',
    'The nucleus holds the cell DNA and directs the cell activities.',
    'Mitochondria release energy from food, so they are the power source of the cell.',
    'The endoplasmic reticulum is a network of membranes that makes proteins and lipids.',
    'The Golgi apparatus sorts, packages and ships proteins to where they are needed.',
  ];
  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(things: [
        Blob('cell', label: 'Cell membrane', at: P(4, 2.5), w: 8, h: 5, tone: hi(0)),
        Prop('nuc', 'nucleus', label: 'Nucleus', at: P(3, 2.4), size: 1.6, tone: hi(1)),
        Blob('er', label: 'Endoplasmic reticulum', at: P(5.8, 1.3), w: 2.4, h: 1.2, tone: hi(3)),
        Prop('golgi', 'golgi', label: 'Golgi apparatus', at: P(6.6, 2.4), tone: hi(4)),
        Prop('mito1', 'mitochondrion', label: 'Mitochondrion', at: P(1.9, 3.7), tone: hi(2)),
        Prop('mito2', 'mitochondrion', label: 'Mitochondrion', at: P(6.6, 3.9), tone: hi(2)),
      ]),
    ],
  );
}