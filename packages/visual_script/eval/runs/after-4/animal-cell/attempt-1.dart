import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Parts of an animal cell',
  steps: [
    'Membrane',
    'Nucleus',
    'Mitochondria',
    'Endoplasmic reticulum',
    'Golgi apparatus',
  ],
  look: 'studio',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'muted';
  final captions = [
    'The cell membrane is a thin outer layer that controls what enters and leaves the cell.',
    "The nucleus holds the cell's DNA and directs its activities.",
    'Mitochondria release energy from food to make ATP for the cell.',
    'The endoplasmic reticulum folds and transports proteins and lipids.',
    'The Golgi apparatus packages, sorts and ships proteins out of the cell.',
  ];
  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(
        things: <Thing>[
          Blob('membrane', label: 'Cell membrane', at: P(0, 0), w: 4.6, h: 3, tone: hi(0)),
          Blob('nucleus', label: 'Nucleus', at: P(-0.9, -0.2), w: 1.6, h: 1.2, tone: hi(1)),
          Node('mito', 'Mitochondria', at: P(1.1, -0.8), shape: 'pill', tone: hi(2)),
          Node('er', 'Endoplasmic reticulum', at: P(1.0, 0.5), shape: 'round', tone: hi(3)),
          Node('golgi', 'Golgi apparatus', at: P(-1.4, 0.9), shape: 'box', tone: hi(4)),
        ],
      ),
    ],
  );
}