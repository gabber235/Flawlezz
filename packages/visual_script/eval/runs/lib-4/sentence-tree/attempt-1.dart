import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Sentence tree',
  steps: ['Sentence', 'Phrases', 'Word classes', 'Words'],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;
  Node n(String id, String label, double x, double y, int from) =>
      Node(id, label, at: P(x, y), tone: s == from ? 'accent' : 'main');

  final caption = [
    'A sentence can be drawn as a tree, with the whole sentence at the top.',
    'The sentence splits into a noun phrase and a verb phrase.',
    'Each phrase splits into word classes: determiners, nouns and verbs.',
    'The words sit at the bottom of the tree, in their original order.',
  ][s];

  return Scene(
    caption: caption,
    parts: [
      Diagram(
        things: <Thing>[
          n('S', 'Sentence', 3, 0, 0),
          if (s >= 1) n('NP', 'Noun phrase', 1.2, 1.2, 1),
          if (s >= 1) n('VP', 'Verb phrase', 4.8, 1.2, 1),
          if (s >= 2) n('d1', 'Determiner', 0.5, 2.4, 2),
          if (s >= 2) n('n1', 'Noun', 2, 2.4, 2),
          if (s >= 2) n('v', 'Verb', 4, 2.4, 2),
          if (s >= 2) n('np2', 'Noun phrase', 5.6, 2.4, 2),
          if (s >= 3) n('w1', 'The', 0.5, 3.6, 3),
          if (s >= 3) n('w2', 'cat', 2, 3.6, 3),
          if (s >= 3) n('w3', 'chased', 4, 3.6, 3),
          if (s >= 3) n('w4', 'the', 5, 3.6, 3),
          if (s >= 3) n('w5', 'mouse', 6.2, 3.6, 3),
        ],
        links: <Link>[
          if (s >= 1) Link('S', 'NP', tone: 'muted'),
          if (s >= 1) Link('S', 'VP', tone: 'muted'),
          if (s >= 2) Link('NP', 'd1', tone: 'muted'),
          if (s >= 2) Link('NP', 'n1', tone: 'muted'),
          if (s >= 2) Link('VP', 'v', tone: 'muted'),
          if (s >= 2) Link('VP', 'np2', tone: 'muted'),
          if (s >= 3) Link('d1', 'w1', tone: 'muted'),
          if (s >= 3) Link('n1', 'w2', tone: 'muted'),
          if (s >= 3) Link('v', 'w3', tone: 'muted'),
          if (s >= 3) Link('np2', 'w4', tone: 'muted'),
          if (s >= 3) Link('np2', 'w5', tone: 'muted'),
        ],
      ),
    ],
    values: [
      Value('Words', s >= 3 ? 5 : 0),
      Value('Phrases', s >= 1 ? 3 : 1),
    ],
  );
}