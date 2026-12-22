import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Sentence tree',
  steps: ['Split the sentence', 'Subject noun phrase', 'Predicate verb phrase', 'Down to the words'],
  look: 'studio',
);

Link l(String a, String b) => Link(a, b, style: 'line');

Scene frame(Frame f) {
  final s = f.step;
  String t(int k) => s == k ? 'accent' : 'main';
  final things = <Thing>[
    Node('S', 'S', sub: 'sentence', at: P(4.2, 0), tone: t(0)),
    Node('NP', 'NP', sub: 'subject', at: P(1.8, 1.5), tone: t(0)),
    Node('VP', 'VP', sub: 'predicate', at: P(6.2, 1.5), tone: t(0)),
    if (s >= 1) Node('Det1', 'Det', at: P(1.0, 3), tone: t(1)),
    if (s >= 1) Node('N1', 'N', at: P(2.6, 3), tone: t(1)),
    if (s >= 2) Node('V', 'V', at: P(5.0, 3), tone: t(2)),
    if (s >= 2) Node('NP2', 'NP', sub: 'object', at: P(7.4, 2.25), tone: t(2)),
    if (s >= 2) Node('Det2', 'Det', at: P(6.8, 3), tone: t(2)),
    if (s >= 2) Node('N2', 'N', at: P(8.2, 3), tone: t(2)),
    if (s >= 3) Node('w1', 'The', at: P(1.0, 4.5)),
    if (s >= 3) Node('w2', 'cat', at: P(2.6, 4.5)),
    if (s >= 3) Node('w3', 'chased', at: P(5.0, 4.5)),
    if (s >= 3) Node('w4', 'the', at: P(6.8, 4.5)),
    if (s >= 3) Node('w5', 'mouse', at: P(8.2, 4.5)),
  ];
  final links = <Link>[
    l('S', 'NP'),
    l('S', 'VP'),
    if (s >= 1) l('NP', 'Det1'),
    if (s >= 1) l('NP', 'N1'),
    if (s >= 2) l('VP', 'V'),
    if (s >= 2) l('VP', 'NP2'),
    if (s >= 2) l('NP2', 'Det2'),
    if (s >= 2) l('NP2', 'N2'),
    if (s >= 3) l('Det1', 'w1'),
    if (s >= 3) l('N1', 'w2'),
    if (s >= 3) l('V', 'w3'),
    if (s >= 3) l('Det2', 'w4'),
    if (s >= 3) l('N2', 'w5'),
  ];
  final captions = [
    'A sentence (S) splits into a noun phrase (NP) and a verb phrase (VP).',
    'The subject noun phrase is built from a determiner and a noun.',
    'The verb phrase holds the verb and an object noun phrase.',
    'Each word sits under its category, so the tree shows the full structure.',
  ];
  return Scene(
    caption: captions[s],
    parts: [Diagram(things: things, links: links)],
  );
}