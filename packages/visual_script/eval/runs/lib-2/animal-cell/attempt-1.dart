import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Parts of an animal cell',
  steps: ['Membrane', 'Nucleus', 'Mitochondria', 'Endoplasmic reticulum', 'Golgi apparatus'],
  look: 'body',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';
  final caption = [
    'The cell membrane is a thin outer layer that controls what enters and leaves the cell.',
    'The nucleus holds the cell\'s DNA and directs its activities.',
    'Mitochondria release energy from food to power the cell.',
    'The endoplasmic reticulum folds and transports proteins and lipids.',
    'The Golgi apparatus sorts, packages and ships proteins out of the cell.',
  ][f.step];
  return Scene(
    caption: caption,
    parts: [
      Diagram(things: [
        Blob('cell', label: 'Cell membrane', at: P(3, 2), w: 7, h: 4.4, tone: hi(0)),
        Prop('nuc', 'nucleus', label: 'Nucleus', at: P(2, 1.8), size: 1.6, tone: hi(1)),
        Prop('mito', 'mitochondrion', label: 'Mitochondrion', at: P(4.6, 1.0), tone: hi(2)),
        Node('er', 'Endoplasmic reticulum', shape: 'pill', at: P(4.4, 2.6), tone: hi(3)),
        Prop('golgi', 'golgi', label: 'Golgi apparatus', at: P(2.2, 3.3), tone: hi(4)),
      ]),
    ],
  );
}