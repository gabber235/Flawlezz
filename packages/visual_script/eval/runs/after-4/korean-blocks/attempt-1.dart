import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Letters combine into syllable blocks',
  steps: ['Separate letters', 'Build 한', 'Build 글'],
);

Scene frame(Frame f) {
  final s = f.step;
  String st(int built) => s == built ? 'accent' : (s > built ? 'good' : 'main');

  final things = <Thing>[
    Node('h', 'ㅎ', at: s >= 1 ? P(0.4, 1.4) : P(0, 2), tone: st(1)),
    Node('a', 'ㅏ', at: s >= 1 ? P(1.2, 1.4) : P(1.5, 2), tone: st(1)),
    Node('n', 'ㄴ', at: s >= 1 ? P(0.8, 2.3) : P(3, 2), tone: st(1)),
    Node('g', 'ㄱ', at: s >= 2 ? P(5.8, 1.4) : P(5, 2), tone: st(2)),
    Node('eu', 'ㅡ', at: s >= 2 ? P(6.6, 1.8) : P(6.5, 2), tone: st(2)),
    Node('l', 'ㄹ', at: s >= 2 ? P(6.2, 2.7) : P(8, 2), tone: st(2)),
    if (s >= 1) Node('han', '한', at: P(1, 0), tone: st(1)),
    if (s >= 2) Node('geul', '글', at: P(6, 0), tone: 'good'),
  ];

  final links = <Link>[
    if (s >= 1) Link('h', 'han', style: 'arrow', tone: 'muted'),
    if (s >= 1) Link('a', 'han', style: 'arrow', tone: 'muted'),
    if (s >= 1) Link('n', 'han', style: 'arrow', tone: 'muted'),
    if (s >= 2) Link('g', 'geul', style: 'arrow', tone: 'muted'),
    if (s >= 2) Link('eu', 'geul', style: 'arrow', tone: 'muted'),
    if (s >= 2) Link('l', 'geul', style: 'arrow', tone: 'muted'),
  ];

  final caption = [
    'Each letter is written on its own: ㅎ, ㅏ and ㄴ are the parts of 한, and ㄱ, ㅡ and ㄹ are the parts of 글.',
    'ㅎ goes top left, ㅏ to its right, and ㄴ underneath, so the three letters form the block 한.',
    'ㄱ goes top, ㅡ sits in the middle, and ㄹ goes underneath, so the three letters form the block 글.',
  ][s];

  return Scene(
    caption: caption,
    parts: [Diagram(things: things, links: links)],
    values: [Value('Blocks made', s == 0 ? 0 : (s == 1 ? 1 : 2))],
  );
}