import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'How Korean letters form a syllable block',
  steps: ['Letters', 'Build 한', 'Build 글'],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;
  final hanOn = s >= 1;
  final geulOn = s >= 2;

  final hanLetterTone = s == 0 ? 'main' : (s == 1 ? 'accent' : 'good');
  final geulLetterTone = s == 0 ? 'main' : (s == 1 ? 'muted' : 'accent');
  final hanBlockTone = s == 2 ? 'good' : 'accent';

  final captions = [
    'Each syllable block is built from letters: ㅎ, ㅏ and ㄴ make 한, and ㄱ, ㅡ and ㄹ make 글.',
    '한 stacks the initial ㅎ, the vowel ㅏ and the final ㄴ into one square block.',
    '글 stacks ㄱ, ㅡ and ㄹ the same way. Each block reads as one syllable.',
  ];

  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: [
          Node('h', 'ㅎ', sub: 'h · initial', shape: 'round', at: P(0, 0), tone: hanLetterTone),
          Node('a', 'ㅏ', sub: 'a · vowel', shape: 'round', at: P(1, 0), tone: hanLetterTone),
          Node('n', 'ㄴ', sub: 'n · final', shape: 'round', at: P(2, 0), tone: hanLetterTone),
          Node('g', 'ㄱ', sub: 'g · initial', shape: 'round', at: P(4, 0), tone: geulLetterTone),
          Node('eu', 'ㅡ', sub: 'eu · vowel', shape: 'round', at: P(5, 0), tone: geulLetterTone),
          Node('l', 'ㄹ', sub: 'l · final', shape: 'round', at: P(6, 0), tone: geulLetterTone),
          if (hanOn)
            Node('han', '한', sub: 'han', shape: 'box', at: P(1, 2.5), tone: hanBlockTone),
          if (geulOn)
            Node('geul', '글', sub: 'geul', shape: 'box', at: P(5, 2.5), tone: 'accent'),
        ],
        links: [
          if (hanOn) Link('h', 'han', tone: hanLetterTone),
          if (hanOn) Link('a', 'han', tone: hanLetterTone),
          if (hanOn) Link('n', 'han', tone: hanLetterTone),
          if (geulOn) Link('g', 'geul', tone: geulLetterTone),
          if (geulOn) Link('eu', 'geul', tone: geulLetterTone),
          if (geulOn) Link('l', 'geul', tone: geulLetterTone),
        ],
      ),
    ],
    values: [
      Value('Blocks built', s == 0 ? 0 : (s == 1 ? 1 : 2)),
      Value('Letters used', s == 0 ? 0 : (s == 1 ? 3 : 6)),
    ],
  );
}