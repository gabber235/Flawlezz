import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Sentence tree',
  steps: ['The sentence', 'Phrases', 'Words'],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;
  String hi(int i) => s == i ? 'accent' : 'main';

  final things = <Thing>[
    Node('S', 'Sentence', sub: 'S', at: P(4, 0), tone: hi(0), shape: 'pill'),
    if (s >= 1) ...<Thing>[
      Node('NP', 'Noun phrase', sub: 'NP', at: P(1.5, 1.5), tone: hi(1), shape: 'pill'),
      Node('VP', 'Verb phrase', sub: 'VP', at: P(6, 1.5), tone: hi(1), shape: 'pill'),
      Node('NP2', 'Noun phrase', sub: 'NP', at: P(7.2, 3), tone: hi(1), shape: 'pill'),
    ],
    if (s >= 2) ...<Thing>[
      Node('det1', 'The', sub: 'Det', at: P(0.9, 3), tone: hi(2), shape: 'round'),
      Node('n1', 'cat', sub: 'N', at: P(2.1, 3), tone: hi(2), shape: 'round'),
      Node('v', 'chased', sub: 'V', at: P(4.8, 3), tone: hi(2), shape: 'round'),
      Node('det2', 'the', sub: 'Det', at: P(6.4, 4.5), tone: hi(2), shape: 'round'),
      Node('n2', 'mouse', sub: 'N', at: P(8, 4.5), tone: hi(2), shape: 'round'),
    ],
  ];

  final links = <Link>[
    if (s >= 1) ...<Link>[
      Link('S', 'NP', style: 'line'),
      Link('S', 'VP', style: 'line'),
      Link('VP', 'NP2', style: 'line'),
    ],
    if (s >= 2) ...<Link>[
      Link('NP', 'det1', style: 'line'),
      Link('NP', 'n1', style: 'line'),
      Link('VP', 'v', style: 'line'),
      Link('NP2', 'det2', style: 'line'),
      Link('NP2', 'n2', style: 'line'),
    ],
  ];

  final caption = [
    'The sentence is the top node. It splits into a subject and a predicate.',
    'The subject is a noun phrase. The predicate is a verb phrase, which contains another noun phrase.',
    'Each word hangs below the phrase it belongs to: determiners, nouns and the verb.',
  ][s];

  return Scene(
    caption: caption,
    parts: [Diagram(things: things, links: links)],
    values: [Value('Level', ['Sentence', 'Phrases', 'Words'][s])],
  );
}