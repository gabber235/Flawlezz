import 'dart:math';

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

const captions = [
  'The membrane is the outer boundary of the cell. It controls which substances pass into and out of the cell.',
  "The nucleus stores the cell's DNA and directs activities such as growth and protein production.",
  "Mitochondria release energy from food through cellular respiration, producing most of the cell's ATP.",
  'The endoplasmic reticulum is a network of membranes that folds and transports proteins and makes lipids.',
  'The Golgi apparatus sorts, packages and ships proteins and lipids in vesicles to where they are needed.',
];

const labelNames = ['Membrane', 'Nucleus', 'Mitochondria', 'ER', 'Golgi'];

String toneFor(int part, int step) => part == step ? 'accent' : 'muted';

Poly blob(
  String id,
  double cx,
  double cy,
  double rx,
  double ry,
  String tone,
) => Poly(
  id,
  [
    for (var i = 0; i < 20; i++)
      P(cx + rx * cos(2 * pi * i / 20), cy + ry * sin(2 * pi * i / 20)),
  ],
  tone: tone,
  closed: true,
  fill: true,
);

Scene frame(Frame f) {
  final s = f.step;

  final leaderStart = [P(40, 18), P(40, 46), P(42, 82), P(120, 36), P(122, 70)];
  final leaderEnd = [P(55, 25), P(62, 46), P(49, 71), P(104, 36), P(103, 70)];
  final labelPos = [P(24, 14), P(24, 46), P(24, 86), P(140, 36), P(140, 70)];

  return Scene(
    caption: captions[s],
    parts: [
      Sketch([
        // Membrane: outer boundary
        Circle('membrane', P(80, 50), 36, tone: toneFor(0, s), fill: false),

        // Nucleus with nucleolus
        Circle('nucleus', P(74, 46), 12, tone: toneFor(1, s)),
        Circle('nucleolus', P(76, 44), 4, tone: toneFor(1, s)),

        // Mitochondria
        blob('mito1', 58, 70, 9, 5, toneFor(2, s)),
        blob('mito2', 66, 24, 7, 3.5, toneFor(2, s)),

        // Endoplasmic reticulum: folded wavy membrane
        Poly(
          'er',
          [for (var i = 0; i <= 8; i++) P(100 + 4 * sin(i * 1.2), 24 + i * 4.5)],
          tone: toneFor(3, s),
        ),

        // Golgi apparatus: stacked curved cisternae
        for (var k = 0; k < 3; k++)
          Poly(
            'golgi$k',
            [
              for (var j = 0; j <= 9; j++)
                P(84 + j * 2.0, 64 + k * 4.0 + (2 * j - 9) * (2 * j - 9) * 0.05),
            ],
            tone: toneFor(4, s),
          ),
        Circle('vesicle', P(96, 60), 2.5, tone: toneFor(4, s)),

        // Pointer for the current step
        Seg('leader', leaderStart[s], leaderEnd[s], tone: 'accent'),
        Label('label', labelPos[s], labelNames[s], tone: 'accent'),
      ]),
    ],
  );
}