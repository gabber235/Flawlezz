import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Parts of an animal cell',
  steps: [
    'Cell membrane',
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
    'The nucleus holds the cell\'s DNA and directs its activities.',
    'Mitochondria release energy from food to make ATP, the cell\'s energy currency.',
    'The endoplasmic reticulum is a network of membranes that builds proteins and lipids.',
    'The Golgi apparatus sorts, packages and ships proteins to where they are needed.',
  ];

  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(
        things: <Thing>[
          Blob('membrane', label: 'Cell membrane', at: P(0, 0), w: 6, h: 4, tone: hi(0)),
          Blob('nucleus', label: 'Nucleus', at: P(-1, 0), w: 2, h: 1.6, tone: hi(1)),
          Node('mito', 'Mitochondria', sub: 'Makes ATP', shape: 'pill', at: P(1.5, -0.9), tone: hi(2)),
          Node('er', 'Endoplasmic reticulum', sub: 'Builds proteins', shape: 'round', at: P(-1.6, 1.2), tone: hi(3)),
          Node('golgi', 'Golgi apparatus', sub: 'Ships proteins', shape: 'round', at: P(1.8, 1.2), tone: hi(4)),
        ],
      ),
    ],
  );
}