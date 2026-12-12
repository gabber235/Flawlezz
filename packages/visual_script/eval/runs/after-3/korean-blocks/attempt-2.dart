import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Letters into syllable blocks',
  steps: ['Letters', 'Stack into blocks', 'Two blocks'],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;
  final stacked = s >= 1;
  final moving = s == 2 ? 'good' : 'accent';

  // (id, letter, loose position in the row, position inside its block)
  final letters = [
    ('h', 'ㅎ', P(0.5, 2.2), P(1.2, -0.4)),
    ('a', 'ㅏ', P(1.5, 2.2), P(1.9, 0)),
    ('n', 'ㄴ', P(2.5, 2.2), P(1.2, 0.45)),
    ('g', 'ㄱ', P(3.5, 2.2), P(4.5, -0.45)),
    ('eu', 'ㅡ', P(4.5, 2.2), P(4.5, 0)),
    ('l', 'ㄹ', P(5.5, 2.2), P(4.5, 0.45)),
  ];

  return Scene(
    caption: [
      'Each letter starts as a separate piece.',
      'ㅎ, ㅏ and ㄴ stack into 한; ㄱ, ㅡ and ㄹ stack into 글.',
      'Each block is one syllable, read as a single unit.',
    ][s],
    parts: [
      Diagram(
        things: [
          if (stacked) Blob('b1', at: P(1.5, 0), w: 2.2, h: 1.6, tone: 'muted'),
          if (stacked) Blob('b2', at: P(4.5, 0), w: 2.2, h: 1.6, tone: 'muted'),
          for (final l in letters)
            Node(
              l.$1,
              l.$2,
              at: stacked ? l.$4 : l.$3,
              shape: 'round',
              tone: stacked ? moving : 'main',
            ),
          if (stacked) Node('syl1', '한', at: P(1.5, 1.3), shape: 'pill', tone: 'main'),
          if (stacked) Node('syl2', '글', at: P(4.5, 1.3), shape: 'pill', tone: 'main'),
        ],
        links: [],
      ),
    ],
  );
}