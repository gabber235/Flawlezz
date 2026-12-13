import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Letters into syllable blocks',
  steps: ['Build 한', 'Build 글', 'Compare'],
  look: 'studio',
);

Scene frame(Frame f) {
  final sets = [
    ['ㅎ', 'ㅏ', 'ㄴ'],
    ['ㄱ', 'ㅡ', 'ㄹ'],
  ];
  final blocks = ['한', '글'];
  final roles = ['onset', 'vowel', 'coda'];
  final shown = f.step == 2 ? [0, 1] : [f.step];
  final things = <Thing>[];
  final links = <Link>[];

  for (final s in shown) {
    final x0 = f.step == 2 ? s * 6.0 : 0.0;
    const y = 2.0;
    final tone = f.step == 2 ? 'main' : 'accent';
    for (var i = 0; i < 3; i++) {
      final id = 'L$s$i';
      things.add(Node(id, sets[s][i], sub: roles[i], at: P(x0, y + (i - 1) * 1.4), tone: tone));
      links.add(Link(id, 'B$s'));
    }
    things.add(Node('B$s', blocks[s], at: P(x0 + 3.2, y), shape: 'round', tone: 'good'));
  }

  return Scene(
    caption: [
      'ㅎ, ㅏ and ㄴ join into one syllable block: 한.',
      'ㄱ, ㅡ and ㄹ join into one syllable block: 글.',
      'The same rule builds both blocks: letters are read in order and combined into one block.',
    ][f.step],
    parts: [Diagram(things: things, links: links)],
    values: [
      Value('Letters', 3),
      Value('Block', f.step == 2 ? '한, 글' : blocks[f.step]),
    ],
  );
}