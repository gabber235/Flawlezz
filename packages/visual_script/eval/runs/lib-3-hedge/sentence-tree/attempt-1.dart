import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Sentence tree',
  steps: ['The sentence', 'Two phrases', 'Subject words', 'Verb and object', 'Object words'],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;
  String hi(int i) => s == i ? 'accent' : 'main';
  return Scene(
    caption: [
      'The whole sentence is a clause, labelled S.',
      'S splits into a noun phrase (NP) and a verb phrase (VP).',
      'The subject NP holds a determiner and a noun.',
      'The VP holds a verb and a second NP, the object.',
      'The object NP holds a determiner and a noun.',
    ][s],
    parts: [
      Diagram(things: [
        Node('S', 'S', sub: 'sentence', at: P(4, 0), shape: 'round', tone: hi(0)),
        if (s >= 1) Node('NP', 'NP', sub: 'noun phrase', at: P(2, 1), shape: 'round', tone: hi(1)),
        if (s >= 1) Node('VP', 'VP', sub: 'verb phrase', at: P(6, 1), shape: 'round', tone: hi(1)),
        if (s >= 2) Node('the1', 'The', sub: 'determiner', at: P(1.2, 2), shape: 'box', tone: hi(2)),
        if (s >= 2) Node('cat', 'cat', sub: 'noun', at: P(2.8, 2), shape: 'box', tone: hi(2)),
        if (s >= 3) Node('chased', 'chased', sub: 'verb', at: P(5, 2), shape: 'box', tone: hi(3)),
        if (s >= 3) Node('NP2', 'NP', sub: 'object', at: P(7.2, 2), shape: 'round', tone: hi(3)),
        if (s >= 4) Node('the2', 'the', sub: 'determiner', at: P(6.4, 3), shape: 'box', tone: hi(4)),
        if (s >= 4) Node('mouse', 'mouse', sub: 'noun', at: P(8, 3), shape: 'box', tone: hi(4)),
      ], links: [
        if (s >= 1) Link('S', 'NP', style: 'line'),
        if (s >= 1) Link('S', 'VP', style: 'line'),
        if (s >= 2) Link('NP', 'the1', style: 'line'),
        if (s >= 2) Link('NP', 'cat', style: 'line'),
        if (s >= 3) Link('VP', 'chased', style: 'line'),
        if (s >= 3) Link('VP', 'NP2', style: 'line'),
        if (s >= 4) Link('NP2', 'the2', style: 'line'),
        if (s >= 4) Link('NP2', 'mouse', style: 'line'),
      ]),
    ],
    values: [Value('Words placed', [0, 0, 2, 3, 5][s])],
  );
}