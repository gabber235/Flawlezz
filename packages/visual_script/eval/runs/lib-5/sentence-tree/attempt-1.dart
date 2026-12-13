import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Sentence tree',
  steps: ['Sentence', 'Noun phrases', 'Verb phrase', 'Words'],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;
  String hi(int level) => s == level ? 'accent' : 'muted';

  final things = <Thing>[
    Node('S', 'S', at: P(3, 0), tone: hi(0)),
    Node('np1', 'NP', at: P(0.75, 1.2), tone: hi(1)),
    Node('vp', 'VP', at: P(3.9, 1.2), tone: hi(2)),
    Node('np2', 'NP', at: P(5.25, 2.4), tone: hi(2)),
    Node('w1', 'The', sub: 'Det', at: P(0, 3.6), tone: hi(3)),
    Node('w2', 'cat', sub: 'N', at: P(1.5, 3.6), tone: hi(3)),
    Node('w3', 'chased', sub: 'V', at: P(3, 3.6), tone: hi(3)),
    Node('w4', 'the', sub: 'Det', at: P(4.5, 3.6), tone: hi(3)),
    Node('w5', 'mouse', sub: 'N', at: P(6, 3.6), tone: hi(3)),
  ];

  final links = <Link>[
    Link('S', 'np1', tone: 'muted'),
    Link('S', 'vp', tone: 'muted'),
    Link('np1', 'w1', tone: 'muted'),
    Link('np1', 'w2', tone: 'muted'),
    Link('vp', 'w3', tone: 'muted'),
    Link('vp', 'np2', tone: 'muted'),
    Link('np2', 'w4', tone: 'muted'),
    Link('np2', 'w5', tone: 'muted'),
  ];

  final captions = [
    'The sentence is the top node: it splits into a noun phrase and a verb phrase.',
    'The subject "The cat" and the object "the mouse" are both noun phrases.',
    'The verb phrase holds the verb "chased" and the object noun phrase.',
    'Each word sits at the bottom of the tree, labelled with its word class.',
  ];

  return Scene(
    caption: captions[s],
    parts: [Diagram(things: things, links: links)],
    values: [Value('Words', 5)],
  );
}