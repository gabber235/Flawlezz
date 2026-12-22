import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Sentence tree: The cat chased the mouse',
  steps: ['Sentence', 'Phrases', 'Word classes', 'Words'],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;
  String hi(int i) => s == i ? 'accent' : 'main';
  return Scene(
    caption: [
      'The whole sentence is one unit, S.',
      'S splits into a noun phrase (NP) and a verb phrase (VP). The object NP sits inside the VP.',
      'Each phrase breaks into word classes: determiner (Det), noun (N) and verb (V).',
      'Each word class branches down to its word.',
    ][s],
    parts: [
      Diagram(
        things: [
          Node('S', 'S', shape: 'round', tone: hi(0)),
          if (s >= 1) Node('NP', 'NP', shape: 'round', tone: hi(1)),
          if (s >= 1) Node('VP', 'VP', shape: 'round', tone: hi(1)),
          if (s >= 1) Node('NP2', 'NP', shape: 'round', tone: hi(1)),
          if (s >= 2) Node('Det1', 'Det', shape: 'round', tone: hi(2)),
          if (s >= 2) Node('N1', 'N', shape: 'round', tone: hi(2)),
          if (s >= 2) Node('V', 'V', shape: 'round', tone: hi(2)),
          if (s >= 2) Node('Det2', 'Det', shape: 'round', tone: hi(2)),
          if (s >= 2) Node('N2', 'N', shape: 'round', tone: hi(2)),
          if (s >= 3) Node('w1', 'The', shape: 'box', tone: hi(3)),
          if (s >= 3) Node('w2', 'cat', shape: 'box', tone: hi(3)),
          if (s >= 3) Node('w3', 'chased', shape: 'box', tone: hi(3)),
          if (s >= 3) Node('w4', 'the', shape: 'box', tone: hi(3)),
          if (s >= 3) Node('w5', 'mouse', shape: 'box', tone: hi(3)),
        ],
        links: [
          if (s >= 1) Link('S', 'NP', style: 'line'),
          if (s >= 1) Link('S', 'VP', style: 'line'),
          if (s >= 1) Link('VP', 'NP2', style: 'line'),
          if (s >= 2) Link('NP', 'Det1', style: 'line'),
          if (s >= 2) Link('NP', 'N1', style: 'line'),
          if (s >= 2) Link('VP', 'V', style: 'line'),
          if (s >= 2) Link('NP2', 'Det2', style: 'line'),
          if (s >= 2) Link('NP2', 'N2', style: 'line'),
          if (s >= 3) Link('Det1', 'w1', style: 'line'),
          if (s >= 3) Link('N1', 'w2', style: 'line'),
          if (s >= 3) Link('V', 'w3', style: 'line'),
          if (s >= 3) Link('Det2', 'w4', style: 'line'),
          if (s >= 3) Link('N2', 'w5', style: 'line'),
        ],
        layout: 'down',
      ),
    ],
  );
}