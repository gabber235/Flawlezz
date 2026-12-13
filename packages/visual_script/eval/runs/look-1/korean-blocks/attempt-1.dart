import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Letters into syllable blocks',
  steps: ['Letters of 한', 'Build 한', 'Letters of 글', 'Build 글'],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;
  final han = s < 2;
  final built = s.isOdd;
  final letters = han ? ['ㅎ', 'ㅏ', 'ㄴ'] : ['ㄱ', 'ㅡ', 'ㄹ'];
  final roles = ['initial', 'vowel', 'final'];
  final block = han ? '한' : '글';

  return Scene(
    caption: [
      '한 is made of three letters: ㅎ, ㅏ and ㄴ.',
      'The three letters stack into one square block: 한.',
      '글 is made of three letters: ㄱ, ㅡ and ㄹ.',
      'The three letters stack into one square block: 글.',
    ][s],
    parts: [
      Diagram(
        things: [
          for (var i = 0; i < 3; i++)
            Node(
              'l$i',
              letters[i],
              sub: roles[i],
              at: P(0, i * 1.4),
              tone: built ? 'main' : 'accent',
            ),
          Node(
            'blk',
            block,
            at: P(3, 1.4),
            shape: 'box',
            tone: built ? 'good' : 'muted',
          ),
        ],
        links: [
          if (built)
            for (var i = 0; i < 3; i++)
              Link('l$i', 'blk', style: 'arrow', tone: 'good'),
        ],
      ),
    ],
    values: [Value('Blocks', built ? 1 : 0)],
  );
}