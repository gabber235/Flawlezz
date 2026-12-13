import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Letters into syllable blocks',
  steps: ['한 from three letters', '글 from three letters', 'Two blocks side by side'],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;
  final han = s == 0 || s == 2;
  final geul = s == 1 || s == 2;
  final letters = ['ㅎ', 'ㅏ', 'ㄴ', 'ㄱ', 'ㅡ', 'ㄹ'];

  final spots = <Spot>[
    for (var i = 0; i < 6; i++)
      Spot('tile${i + 1}',
          label: letters[i],
          tone: (i < 3 ? han : geul) ? 'accent' : 'main'),
    Spot('lifted', label: ['한', '글', '한 글'][s]),
  ];

  final params = <Param>[
    Param('lift1', han ? 1 : 0),
    Param('lift2', han ? 1 : 0),
    Param('lift3', han ? 1 : 0),
    Param('lift4', geul ? 1 : 0),
    Param('lift5', geul ? 1 : 0),
    Param('lift6', geul ? 1 : 0),
    Param('gap3', s == 2 ? 1 : 0),
  ];

  return Scene(
    caption: [
      'ㅎ, ㅏ and ㄴ stack into one block: 한 (han).',
      'ㄱ, ㅡ and ㄹ stack into one block: 글 (geul).',
      'Each block is written as one syllable, so 한글 is two blocks.',
    ][s],
    parts: [
      Diagram(things: [
        Subject('r', 'letter-tile-rack',
            at: P(0, 0), size: 3.5, spots: spots, params: params),
      ]),
    ],
    values: [
      Value('Letters', 3),
      Value('Block', ['한', '글', '한글'][s]),
      Value('Syllables', s == 2 ? 2 : 1),
    ],
  );
}