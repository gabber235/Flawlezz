import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Parts of an animal cell',
  steps: ['Cell membrane', 'Nucleus', 'Mitochondria', 'Endoplasmic reticulum', 'Golgi apparatus'],
  look: 'body',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';
  final caption = [
    "The cell membrane is a thin barrier that controls what enters and leaves the cell.",
    "The nucleus stores the cell's DNA and directs the cell's activities.",
    "Mitochondria release energy from food to power the cell.",
    "The endoplasmic reticulum is a network of membranes that builds proteins and lipids.",
    "The Golgi apparatus sorts, packages and ships proteins to where they are needed.",
  ][f.step];
  return Scene(
    caption: caption,
    parts: [
      Diagram(things: [
        Blob('membrane', label: 'Cell membrane', at: P(3, 2), w: 7, h: 4.4, tone: hi(0)),
        Prop('nuc', 'nucleus', label: 'Nucleus', at: P(2.2, 2), size: 1.6, tone: hi(1)),
        Prop('mito', 'mitochondrion', label: 'Mitochondrion', at: P(4.8, 1.3), tone: hi(2)),
        Node('er', 'Endoplasmic reticulum', at: P(3.6, 0.9), shape: 'pill', tone: hi(3)),
        Prop('golgi', 'golgi', label: 'Golgi apparatus', at: P(4.6, 3.1), tone: hi(4)),
      ]),
    ],
    values: [
      Value('Part', ['Membrane', 'Nucleus', 'Mitochondria', 'ER', 'Golgi'][f.step]),
    ],
  );
}