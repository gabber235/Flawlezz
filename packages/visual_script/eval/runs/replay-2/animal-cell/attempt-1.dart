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
  final s = f.step;
  String tone(int i) => s == i ? 'accent' : 'muted';

  return Scene(
    caption: [
      'The cell membrane is a thin boundary that controls what enters and leaves the cell.',
      'The nucleus holds the cell\'s DNA and directs its activities.',
      'Mitochondria release energy from food to power the cell.',
      'The endoplasmic reticulum folds and transports proteins and lipids.',
      'The Golgi apparatus packages, sorts and ships proteins out of the cell.',
    ][s],
    parts: [
      Diagram(
        things: [
          Blob('membrane', label: 'Cell membrane', at: P(3, 2), w: 6, h: 4, tone: tone(0)),
          Blob('nucleus', label: 'Nucleus', at: P(2.2, 2), w: 1.8, h: 1.3, tone: tone(1)),
          Node('mito', 'Mitochondria', at: P(4.6, 1.2), shape: 'pill', tone: tone(2)),
          Node('er', 'Endoplasmic reticulum', at: P(4.3, 2.8), shape: 'box', tone: tone(3)),
          Node('golgi', 'Golgi apparatus', at: P(1.8, 3.3), shape: 'round', tone: tone(4)),
        ],
        links: [],
      ),
    ],
  );
}