import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'How letters form a syllable block',
  steps: ['Separate letters', 'Build 한', 'Build 글'],
);

Scene frame(Frame f) {
  final s = f.step;
  final captions = [
    'Korean letters are written separately before they are combined.',
    '한 is one block made of ㅎ, ㅏ and ㄴ.',
    '글 is one block made of ㄱ, ㅡ and ㄹ.',
  ];

  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: <Thing>[
          Node('h', 'ㅎ', sub: 'consonant', at: P(0, 2), tone: s == 1 ? 'accent' : (s == 2 ? 'good' : 'main')),
          Node('a', 'ㅏ', sub: 'vowel', at: P(1, 2), tone: s == 1 ? 'accent' : (s == 2 ? 'good' : 'main')),
          Node('n', 'ㄴ', sub: 'consonant', at: P(2, 2), tone: s == 1 ? 'accent' : (s == 2 ? 'good' : 'main')),
          Node('g', 'ㄱ', sub: 'consonant', at: P(4, 2), tone: s == 2 ? 'accent' : 'main'),
          Node('eu', 'ㅡ', sub: 'vowel', at: P(5, 2), tone: s == 2 ? 'accent' : 'main'),
          Node('l', 'ㄹ', sub: 'consonant', at: P(6, 2), tone: s == 2 ? 'accent' : 'main'),
          if (s >= 1)
            Node('han', '한', at: P(1, 0.4), shape: 'pill', tone: s == 1 ? 'accent' : 'good'),
          if (s >= 2)
            Node('geul', '글', at: P(5, 0.4), shape: 'pill', tone: 'accent'),
        ],
        links: <Link>[
          if (s >= 1) ...[
            Link('h', 'han', style: 'arrow'),
            Link('a', 'han', style: 'arrow'),
            Link('n', 'han', style: 'arrow'),
          ],
          if (s >= 2) ...[
            Link('g', 'geul', style: 'arrow'),
            Link('eu', 'geul', style: 'arrow'),
            Link('l', 'geul', style: 'arrow'),
          ],
        ],
      ),
    ],
    values: [
      Value('Blocks built', s == 0 ? 0 : (s == 1 ? 1 : 2)),
    ],
  );
}