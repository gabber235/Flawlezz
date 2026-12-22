import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Sentence tree: The cat chased the mouse',
  steps: ['Sentence', 'Phrases', 'Words'],
);

Scene frame(Frame f) {
  String hi(int level) => f.step == level ? 'accent' : 'main';
  final caption = [
    'The whole sentence (S) splits into a noun phrase (NP) and a verb phrase (VP).',
    'The NP and VP each split further into their parts.',
    'Each word hangs below the part of speech that it belongs to.',
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      Diagram(
        things: <Thing>[
          Node('S', 'S', sub: 'sentence', at: P(2, 0), tone: hi(0)),
          if (f.step >= 1) ...[
            Node('NP', 'NP', sub: 'noun phrase', at: P(1, 1), tone: hi(1)),
            Node('VP', 'VP', sub: 'verb phrase', at: P(3.2, 1), tone: hi(1)),
          ],
          if (f.step >= 2) ...[
            Node('Det1', 'The', sub: 'determiner', at: P(0.5, 2), tone: hi(2)),
            Node('N1', 'cat', sub: 'noun', at: P(1.5, 2), tone: hi(2)),
            Node('V', 'chased', sub: 'verb', at: P(2.7, 2), tone: hi(2)),
            Node('NP2', 'NP', sub: 'noun phrase', at: P(3.9, 2), tone: hi(1)),
            Node('Det2', 'the', sub: 'determiner', at: P(3.4, 3), tone: hi(2)),
            Node('N2', 'mouse', sub: 'noun', at: P(4.4, 3), tone: hi(2)),
          ],
        ],
        links: <Link>[
          if (f.step >= 1) ...[
            Link('S', 'NP', style: 'line'),
            Link('S', 'VP', style: 'line'),
          ],
          if (f.step >= 2) ...[
            Link('NP', 'Det1', style: 'line'),
            Link('NP', 'N1', style: 'line'),
            Link('VP', 'V', style: 'line'),
            Link('VP', 'NP2', style: 'line'),
            Link('NP2', 'Det2', style: 'line'),
            Link('NP2', 'N2', style: 'line'),
          ],
        ],
      ),
    ],
    values: [
      Value('Levels', f.step + 1),
    ],
  );
}