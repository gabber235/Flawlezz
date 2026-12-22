import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Sentence tree',
  steps: ['Whole sentence', 'Two parts', 'Noun phrase', 'Verb phrase', 'Each word'],
  look: 'studio',
);

Scene frame(Frame f) {
  String t(bool on) => on ? 'accent' : 'main';
  final s = f.step;
  return Scene(
    caption: [
      'The whole sentence sits at the top of the tree.',
      'The sentence splits into a noun phrase and a verb phrase.',
      'The noun phrase holds a determiner and a noun: "The cat".',
      'The verb phrase holds the verb "chased" and another noun phrase.',
      'Every word hangs from the phrase that contains it.',
    ][s],
    parts: [
      Diagram(
        things: [
          Node('s', 'Sentence', at: P(4.5, 0), tone: t(s == 0)),
          Node('np', 'Noun phrase', at: P(1.5, 2), tone: t(s == 1 || s == 2)),
          Node('vp', 'Verb phrase', at: P(6.5, 2), tone: t(s == 1 || s == 3)),
          Node('det1', 'The', sub: 'determiner', at: P(0.5, 4), tone: t(s == 2 || s == 4)),
          Node('n1', 'cat', sub: 'noun', at: P(2.5, 4), tone: t(s == 2 || s == 4)),
          Node('v', 'chased', sub: 'verb', at: P(5, 4), tone: t(s == 3 || s == 4)),
          Node('np2', 'Noun phrase', at: P(8, 4), tone: t(s == 3)),
          Node('det2', 'the', sub: 'determiner', at: P(7, 6), tone: t(s == 3 || s == 4)),
          Node('n2', 'mouse', sub: 'noun', at: P(9, 6), tone: t(s == 3 || s == 4)),
        ],
        links: [
          Link('s', 'np', style: 'line'),
          Link('s', 'vp', style: 'line'),
          Link('np', 'det1', style: 'line'),
          Link('np', 'n1', style: 'line'),
          Link('vp', 'v', style: 'line'),
          Link('vp', 'np2', style: 'line'),
          Link('np2', 'det2', style: 'line'),
          Link('np2', 'n2', style: 'line'),
        ],
      ),
    ],
    values: [Value('Words', 5)],
  );
}