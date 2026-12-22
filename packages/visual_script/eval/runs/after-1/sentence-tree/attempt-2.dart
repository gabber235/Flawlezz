import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Sentence tree: The cat chased the mouse',
  steps: ['Phrases', 'Word classes', 'Words'],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;
  final captions = [
    'The sentence splits into a noun phrase (subject) and a verb phrase (predicate).',
    'Each phrase is built from word classes: determiners, nouns and a verb.',
    'Each word sits at the bottom of the tree, under its word class.',
  ];

  final accent = s == 1 ? 'accent' : 'muted';

  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: [
          Node('S', 'Sentence', shape: 'box', tone: 'main', at: P(4, 0)),
          Node('NP', 'Noun phrase', shape: 'box', tone: 'main', at: P(1.25, 1)),
          Node('VP', 'Verb phrase', shape: 'box', tone: 'main', at: P(6.875, 1)),
          Node('NP2', 'Noun phrase', shape: 'box', tone: 'main', at: P(8.75, 2)),
          if (s >= 1) ...[
            Node('Det1', 'Determiner', shape: 'round', tone: accent, at: P(0, 3)),
            Node('N1', 'Noun', shape: 'round', tone: accent, at: P(2.5, 3)),
            Node('V', 'Verb', shape: 'round', tone: accent, at: P(5, 3)),
            Node('Det2', 'Determiner', shape: 'round', tone: accent, at: P(7.5, 3)),
            Node('N2', 'Noun', shape: 'round', tone: accent, at: P(10, 3)),
          ],
          if (s >= 2) ...[
            Node('w1', 'The', shape: 'pill', tone: 'good', at: P(0, 4)),
            Node('w2', 'cat', shape: 'pill', tone: 'good', at: P(2.5, 4)),
            Node('w3', 'chased', shape: 'pill', tone: 'good', at: P(5, 4)),
            Node('w4', 'the', shape: 'pill', tone: 'good', at: P(7.5, 4)),
            Node('w5', 'mouse', shape: 'pill', tone: 'good', at: P(10, 4)),
          ],
        ],
        links: [
          Link('S', 'NP', style: 'line', tone: 'muted'),
          Link('S', 'VP', style: 'line', tone: 'muted'),
          Link('VP', 'NP2', style: 'line', tone: 'muted'),
          if (s >= 1) ...[
            Link('NP', 'Det1', style: 'line', tone: 'muted'),
            Link('NP', 'N1', style: 'line', tone: 'muted'),
            Link('VP', 'V', style: 'line', tone: 'muted'),
            Link('NP2', 'Det2', style: 'line', tone: 'muted'),
            Link('NP2', 'N2', style: 'line', tone: 'muted'),
          ],
          if (s >= 2) ...[
            Link('Det1', 'w1', style: 'line', tone: 'muted'),
            Link('N1', 'w2', style: 'line', tone: 'muted'),
            Link('V', 'w3', style: 'line', tone: 'muted'),
            Link('Det2', 'w4', style: 'line', tone: 'muted'),
            Link('N2', 'w5', style: 'line', tone: 'muted'),
          ],
        ],
      ),
    ],
  );
}