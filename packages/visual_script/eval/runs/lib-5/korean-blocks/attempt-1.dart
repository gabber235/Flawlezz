import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Letters into syllable blocks',
  steps: ['Jamo on the rack', 'Build 한', 'Build 글'],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;
  final letters = ['ㅎ', 'ㅏ', 'ㄴ', 'ㄱ', 'ㅡ', 'ㄹ'];
  bool up(int i) => (s == 1 && i <= 3) || (s == 2 && i >= 4 && i <= 6);
  return Scene(
    caption: [
      'Korean letters, called jamo, sit on the rack. Consonants and vowels combine into syllable blocks.',
      'ㅎ starts the block, ㅏ gives the vowel, and ㄴ closes it: 한.',
      'ㄱ starts the block, ㅡ gives the vowel beneath it, and ㄹ closes it: 글.',
    ][s],
    parts: [
      Diagram(things: [
        Subject('r', 'letter-tile-rack', at: P(0, 0), size: 3.5,
            spots: [
              for (var i = 1; i <= 6; i++)
                Spot('tile$i', label: letters[i - 1], tone: up(i) ? 'accent' : 'main'),
              if (s == 1) Spot('lifted', label: '한', tone: 'good'),
              if (s == 2) Spot('lifted', label: '글', tone: 'good'),
            ],
            params: [
              for (var i = 1; i <= 8; i++) Param('lift$i', up(i) ? 1.0 : 0.0),
            ]),
      ]),
    ],
    values: [
      Value('Jamo used', [0, 3, 3][s]),
      Value('Block', ['none yet', '한', '글'][s]),
      Value('Parts', ['consonant, vowel, consonant', 'ㅎ + ㅏ + ㄴ', 'ㄱ + ㅡ + ㄹ'][s]),
    ],
  );
}