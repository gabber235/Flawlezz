import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Korean syllable blocks',
  steps: ['Loose letters', 'Consonant and vowel', 'Add the final letter', 'Build 글'],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;
  String hi(bool on) => on ? 'accent' : 'main';
  final caption = [
    'Korean letters are written together in square blocks, one block per syllable.',
    'The initial consonant ㅎ sits at the top left, and the vowel ㅏ sits to its right.',
    'The final consonant ㄴ goes underneath, so the block reads 한.',
    'The same method builds 글: ㄱ at the top left, ㅡ to its right, and ㄹ underneath.',
  ][s];
  return Scene(
    caption: caption,
    parts: [
      Diagram(
        things: [
          Node('h', 'ㅎ', sub: 'initial', at: s == 0 ? P(0, 0) : P(1, 0), tone: hi(s == 1)),
          Node('a', 'ㅏ', sub: 'vowel', at: s == 0 ? P(0, 2) : P(2, 0), tone: hi(s == 1)),
          Node('n', 'ㄴ', sub: 'final', at: s < 2 ? P(0, 3.6) : P(1.5, 1.4), tone: hi(s == 2)),
          Node('g', 'ㄱ', sub: 'initial', at: P(4, 0), tone: hi(s == 3)),
          Node('eu', 'ㅡ', sub: 'vowel', at: s < 3 ? P(4, 2) : P(5, 0), tone: hi(s == 3)),
          Node('l', 'ㄹ', sub: 'final', at: s < 3 ? P(4, 3.6) : P(4.5, 1.4), tone: hi(s == 3)),
        ],
        groups: [
          if (s >= 2) Group('han', label: '한', around: ['h', 'a', 'n']),
          if (s >= 3) Group('geul', label: '글', around: ['g', 'eu', 'l']),
        ],
      ),
    ],
    values: [
      Value('Block 1', s >= 2 ? '한' : 'not yet'),
      Value('Block 2', s >= 3 ? '글' : 'not yet'),
    ],
  );
}