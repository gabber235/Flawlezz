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
  look: 'body',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';

  final captions = [
    'The cell membrane is a thin barrier that controls what enters and leaves the cell.',
    'The nucleus stores the cell\'s DNA and directs its activities.',
    'Mitochondria release energy from food to power the cell.',
    'The endoplasmic reticulum folds and transports proteins and lipids.',
    'The Golgi apparatus sorts, packages and ships proteins out of the cell.',
  ];

  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(things: [
        Blob('membrane',
            label: 'Cell membrane',
            at: P(3, 2),
            w: 7,
            h: 4.4,
            tone: hi(0)),
        Blob('er',
            label: 'Endoplasmic reticulum',
            at: P(2.6, 3),
            w: 2.4,
            h: 1.4,
            tone: hi(3)),
        Prop('nuc',
            'nucleus',
            label: 'Nucleus',
            at: P(2.2, 1.6),
            size: 1.6,
            tone: hi(1)),
        Prop('mito',
            'mitochondrion',
            label: 'Mitochondrion',
            at: P(4.8, 1.4),
            tone: hi(2)),
        Prop('golgi',
            'golgi',
            label: 'Golgi apparatus',
            at: P(4.8, 3),
            tone: hi(4)),
      ]),
    ],
  );
}