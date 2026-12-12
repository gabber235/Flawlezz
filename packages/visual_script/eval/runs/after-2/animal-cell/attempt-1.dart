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
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';
  final caption = [
    'The cell membrane is a thin outer layer that controls what enters and leaves the cell.',
    'The nucleus holds the cell\'s DNA and directs its activities.',
    'Mitochondria release energy from food to power the cell.',
    'The endoplasmic reticulum is a network of folded membranes that builds proteins and lipids.',
    'The Golgi apparatus packages, sorts, and ships proteins out of the cell.',
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      Diagram(
        things: <Thing>[
          Blob('cell', label: 'Cell membrane', w: 5, h: 3, at: P(0, 0), tone: hi(0)),
          Node('nucleus', 'Nucleus', sub: 'DNA', shape: 'round', at: P(-1.2, -0.3), tone: hi(1)),
          Node('er', 'Endoplasmic reticulum', sub: 'proteins', at: P(0.9, -0.8), tone: hi(3)),
          Node('mito', 'Mitochondria', sub: 'energy', shape: 'pill', at: P(1.4, 0.6), tone: hi(2)),
          Node('golgi', 'Golgi apparatus', sub: 'shipping', at: P(-0.4, 0.9), tone: hi(4)),
        ],
        links: [
          Link('er', 'golgi', label: 'vesicles', tone: 'muted'),
        ],
      ),
    ],
  );
}