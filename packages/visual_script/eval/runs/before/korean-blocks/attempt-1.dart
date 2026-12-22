import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Building syllable blocks',
  steps: [
    'Parts of 한',
    '하 forms',
    '한 complete',
    'Parts of 글',
    '그 forms',
    '글 complete',
  ],
  inputs: [],
);

Scene frame(Frame f) {
  final s = f.step;
  final inRow = s == 0 || s == 3;
  final showFinal = inRow || s == 2 || s == 5;

  final names = s < 3 ? ['h', 'a', 'n'] : ['g', 'eu', 'l'];
  final chars = s < 3 ? ['ㅎ', 'ㅏ', 'ㄴ'] : ['ㄱ', 'ㅡ', 'ㄹ'];
  const tones = ['main', 'good', 'other'];

  // Row positions before combining; block slots otherwise:
  // initial top left, vowel top right, final bottom centre.
  final pos = inRow
      ? [(35.0, 50.0), (80.0, 50.0), (125.0, 50.0)]
      : [(62.0, 32.0), (100.0, 32.0), (80.0, 70.0)];

  final syllable = ['', '하', '한', '', '그', '글'][s];

  final captions = [
    '한 is built from three letters: ㅎ, ㅏ and ㄴ.',
    'ㅎ goes first and ㅏ beside it. Together they form 하.',
    'ㄴ goes underneath. All three together form the block 한.',
    '글 is built from three letters: ㄱ, ㅡ and ㄹ.',
    'ㄱ goes first and ㅡ beside it. Together they form 그.',
    'ㄹ goes underneath. All three together form the block 글.',
  ];

  return Scene(
    caption: captions[s],
    parts: [
      Sketch([
        if (!inRow)
          Rect('frame', P(45, 12), 70, 80, tone: 'muted', fill: false),
        for (var i = 0; i < 3; i++)
          if (showFinal || i < 2) ...[
            Rect(
              '${names[i]}_box',
              P(pos[i].$1 - 13, pos[i].$2 - 13),
              26,
              26,
              tone: tones[i],
              fill: false,
            ),
            Label(
              '${names[i]}_txt',
              P(pos[i].$1, pos[i].$2),
              chars[i],
              tone: tones[i],
              big: true,
            ),
          ],
        if (syllable.isNotEmpty)
          Label('syllable', P(140, 50), syllable, tone: 'accent', big: true),
      ]),
    ],
    values: [Value('Letters', [3, 2, 3, 3, 2, 3][s])],
  );
}