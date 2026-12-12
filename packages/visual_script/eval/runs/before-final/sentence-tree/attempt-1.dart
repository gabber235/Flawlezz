import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Tree for "The cat chased the mouse"',
  steps: ['Sentence', 'Phrases', 'Word classes', 'Words'],
);

Scene frame(Frame f) {
  final step = f.step;
  final shapes = <Shape>[];

  String toneFor(int level) => level == step ? 'accent' : 'main';

  void node(String id, String text, double x, double y, int level) {
    if (step < level) return;
    shapes.add(Label(id, P(x, y), text, tone: toneFor(level)));
  }

  void edge(String id, double px, double py, double cx, double cy, int level) {
    if (step < level) return;
    shapes.add(Seg(id, P(px, py + 4), P(cx, cy - 4), tone: toneFor(level)));
  }

  // Sentence node
  node('S', 'S', 66, 8, 0);

  // Phrase nodes
  node('NP', 'NP', 31, 30, 1);
  node('VP', 'VP', 101, 30, 1);
  edge('e-S-NP', 66, 8, 31, 30, 1);
  edge('e-S-VP', 66, 8, 101, 30, 1);

  // Word class nodes
  node('Det1', 'Det', 18, 52, 2);
  node('N1', 'N', 44, 52, 2);
  node('V', 'V', 80, 52, 2);
  node('NP2', 'NP', 122, 52, 2);
  edge('e-NP-Det1', 31, 30, 18, 52, 2);
  edge('e-NP-N1', 31, 30, 44, 52, 2);
  edge('e-VP-V', 101, 30, 80, 52, 2);
  edge('e-VP-NP2', 101, 30, 122, 52, 2);

  // Inner determiner and noun of the object phrase
  node('Det2', 'Det', 110, 72, 2);
  node('N2', 'N', 136, 72, 2);
  edge('e-NP2-Det2', 122, 52, 110, 72, 2);
  edge('e-NP2-N2', 122, 52, 136, 72, 2);

  // Words
  node('w-The', 'The', 18, 90, 3);
  node('w-cat', 'cat', 44, 90, 3);
  node('w-chased', 'chased', 80, 90, 3);
  node('w-the', 'the', 110, 90, 3);
  node('w-mouse', 'mouse', 136, 90, 3);
  edge('e-Det1-The', 18, 52, 18, 90, 3);
  edge('e-N1-cat', 44, 52, 44, 90, 3);
  edge('e-V-chased', 80, 52, 80, 90, 3);
  edge('e-Det2-the', 110, 72, 110, 90, 3);
  edge('e-N2-mouse', 136, 72, 136, 90, 3);

  const captions = [
    'The whole sentence is the top node, S.',
    'S splits into a noun phrase (NP) and a verb phrase (VP).',
    'Each phrase splits into word classes: determiners, nouns and the verb.',
    'Each word class node holds one word from the sentence.',
  ];

  return Scene(
    caption: captions[step],
    parts: [Sketch(shapes)],
  );
}