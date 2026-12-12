import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Sentence tree: The cat chased the mouse',
  steps: ['Sentence', 'Phrases', 'Words'],
);

Scene frame(Frame f) {
  String t(int s) => f.step == s ? 'accent' : 'main';
  final caption = [
    'The whole sentence is one unit, labelled S.',
    'S splits into a noun phrase (NP) and a verb phrase (VP).',
    'Each phrase breaks down until every word is a leaf of the tree.',
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      Diagram(
        things: [
          Node('S', 'S', sub: 'sentence', at: P(2.5, 0), shape: 'round', tone: t(0)),
          if (f.step >= 1) ...[
            Node('NP', 'NP', sub: 'noun phrase', at: P(1, 1), shape: 'round', tone: t(1)),
            Node('VP', 'VP', sub: 'verb phrase', at: P(3.75, 1), shape: 'round', tone: t(1)),
          ],
          if (f.step >= 2) ...[
            Node('w1', 'The', sub: 'determiner', at: P(0.5, 3), shape: 'box', tone: t(2)),
            Node('w2', 'cat', sub: 'noun', at: P(1.5, 3), shape: 'box', tone: t(2)),
            Node('w3', 'chased', sub: 'verb', at: P(3, 3), shape: 'box', tone: t(2)),
            Node('NP2', 'NP', sub: 'noun phrase', at: P(4.5, 2), shape: 'round', tone: t(2)),
            Node('w4', 'the', sub: 'determiner', at: P(4, 3), shape: 'box', tone: t(2)),
            Node('w5', 'mouse', sub: 'noun', at: P(5, 3), shape: 'box', tone: t(2)),
          ],
        ],
        links: [
          if (f.step >= 1) ...[
            Link('S', 'NP', style: 'line'),
            Link('S', 'VP', style: 'line'),
          ],
          if (f.step >= 2) ...[
            Link('NP', 'w1', style: 'line'),
            Link('NP', 'w2', style: 'line'),
            Link('VP', 'w3', style: 'line'),
            Link('VP', 'NP2', style: 'line'),
            Link('NP2', 'w4', style: 'line'),
            Link('NP2', 'w5', style: 'line'),
          ],
        ],
      ),
    ],
  );
}