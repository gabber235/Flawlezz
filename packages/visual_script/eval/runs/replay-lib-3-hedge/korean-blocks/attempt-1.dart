import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Korean letters into blocks',
  steps: ['Jamo on the rack', 'Block 한', 'Block 글', 'Word 한글'],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;
  final lift = [
    [0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
    [1.0, 1.0, 1.0, 0.0, 0.0, 0.0],
    [0.0, 0.0, 0.0, 1.0, 1.0, 1.0],
    [1.0, 1.0, 1.0, 1.0, 1.0, 1.0],
  ][s];
  const letters = ['ㅎ', 'ㅏ', 'ㄴ', 'ㄱ', 'ㅡ', 'ㄹ'];

  final spots = <Spot>[
    for (var i = 0; i < 6; i++)
      Spot('tile${i + 1}', label: letters[i], tone: lift[i] == 1.0 ? 'accent' : 'main'),
    if (s > 0)
      Spot('lifted', label: ['', '한', '글', '한글'][s], tone: 'good'),
  ];

  final params = <Param>[
    for (var i = 0; i < 6; i++) Param('lift${i + 1}', lift[i]),
    Param('gap3', s == 3 ? 1.0 : 0.0),
  ];

  return Scene(
    caption: [
      'Korean letters, called jamo, are placed on the rack one at a time.',
      'ㅎ, ㅏ and ㄴ stack into one square block: 한.',
      'ㄱ, ㅡ and ㄹ stack into one square block: 글.',
      'Blocks are read left to right, so 한 and 글 make the word 한글.',
    ][s],
    parts: [
      Diagram(things: [
        Subject('r', 'letter-tile-rack',
            at: P(0, 0), size: 3.5, spots: spots, params: params),
      ]),
    ],
    values: [
      Value('Jamo used', [0, 3, 3, 6][s]),
      Value('Blocks', [0, 1, 1, 2][s]),
    ],
  );
}