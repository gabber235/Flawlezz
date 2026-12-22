import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Sentence structure tree',
  steps: ['Sentence', 'Phrases', 'Word classes', 'Words'],
);

Link line(String a, String b) => Link(a, b, style: 'line');

Scene frame(Frame f) {
  final s = f.step;
  String hi(int i) => s == i ? 'accent' : 'main';
  return Scene(
    caption: [
      'The whole sentence is the top of the tree, labelled S.',
      'S splits into a noun phrase (NP) and a verb phrase (VP).',
      'Each phrase splits into word classes: determiner, noun, verb.',
      'The leaves at the bottom are the words, in sentence order.',
    ][s],
    parts: [
      Diagram(
        things: <Thing>[
          Node('S', 'S', at: P(2.5, 0), tone: hi(0)),
          if (s >= 1) Node('NP', 'NP', at: P(0.5, 1), shape: 'round', tone: hi(1)),
          if (s >= 1) Node('VP', 'VP', at: P(3.5, 1), shape: 'round', tone: hi(1)),
          if (s >= 2) Node('det1', 'Det', at: P(0, 2), shape: 'round', tone: hi(2)),
          if (s >= 2) Node('n1', 'N', at: P(1, 2), shape: 'round', tone: hi(2)),
          if (s >= 2) Node('v', 'V', at: P(3, 2), shape: 'round', tone: hi(2)),
          if (s >= 2) Node('np2', 'NP', at: P(4.5, 2), shape: 'round', tone: hi(2)),
          if (s >= 2) Node('det2', 'Det', at: P(4, 3), shape: 'round', tone: hi(2)),
          if (s >= 2) Node('n2', 'N', at: P(5, 3), shape: 'round', tone: hi(2)),
          if (s >= 3) Node('the1', 'The', at: P(0, 3), tone: 'good'),
          if (s >= 3) Node('cat', 'cat', at: P(1, 3), tone: 'good'),
          if (s >= 3) Node('chased', 'chased', at: P(3, 3), tone: 'good'),
          if (s >= 3) Node('the2', 'the', at: P(4, 4), tone: 'good'),
          if (s >= 3) Node('mouse', 'mouse', at: P(5, 4), tone: 'good'),
        ],
        links: <Link>[
          if (s >= 1) line('S', 'NP'),
          if (s >= 1) line('S', 'VP'),
          if (s >= 2) line('NP', 'det1'),
          if (s >= 2) line('NP', 'n1'),
          if (s >= 2) line('VP', 'v'),
          if (s >= 2) line('VP', 'np2'),
          if (s >= 2) line('np2', 'det2'),
          if (s >= 2) line('np2', 'n2'),
          if (s >= 3) line('det1', 'the1'),
          if (s >= 3) line('n1', 'cat'),
          if (s >= 3) line('v', 'chased'),
          if (s >= 3) line('det2', 'the2'),
          if (s >= 3) line('n2', 'mouse'),
        ],
      ),
    ],
  );
}