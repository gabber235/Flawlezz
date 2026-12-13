import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Parts of an animal cell',
  steps: ['Membrane', 'Nucleus', 'Mitochondria', 'Endoplasmic reticulum', 'Golgi apparatus'],
  look: 'body',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';
  final captions = [
    "The cell membrane is a flexible layer that controls what enters and leaves the cell.",
    "The nucleus holds the cell's DNA and directs its activities.",
    "Mitochondria release energy from food to power the cell.",
    "The endoplasmic reticulum is a network of folded membranes that builds proteins and lipids.",
    "The Golgi apparatus sorts, packages and ships proteins out of the cell.",
  ];
  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(things: [
        Blob('cell', label: 'Cell membrane', at: P(3, 2), w: 7, h: 4.4,
            tone: f.step == 0 ? 'accent' : 'other'),
        Prop('nuc', 'nucleus', label: 'Nucleus', at: P(1.6, 2.0), size: 1.6, tone: hi(1)),
        Prop('mito', 'mitochondrion', label: 'Mitochondria', at: P(4.8, 0.8), tone: hi(2)),
        Node('er', 'Endoplasmic reticulum', at: P(3.6, 3.6), shape: 'round', tone: hi(3)),
        Prop('golgi', 'golgi', label: 'Golgi apparatus', at: P(6.2, 3.0), tone: hi(4)),
      ]),
    ],
    values: [Value('Step', '${f.step + 1} of 5')],
  );
}