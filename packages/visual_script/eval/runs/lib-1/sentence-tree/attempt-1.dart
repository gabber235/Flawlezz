import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Sentence tree',
  steps: ['Whole sentence', 'Noun phrase', 'Verb phrase', 'Words'],
  look: 'studio',
);

Scene frame(Frame f) {
  final groups = [
    {'S'},
    {'NP', 'det1', 'n1'},
    {'VP', 'v', 'np2', 'det2', 'n2'},
    {'det1', 'n1', 'v', 'det2', 'n2'},
  ];
  final hot = groups[f.step];

  String tone(String id) =>
      hot.contains(id) ? (f.step == 3 ? 'good' : 'accent') : 'main';

  return Scene(
    caption: [
      'A sentence (S) splits into a noun phrase and a verb phrase.',
      'The noun phrase "the cat" is the subject: a determiner and a noun.',
      'The verb phrase holds the verb and its object, "the mouse".',
      'Each word sits at the bottom of the tree, with its part of speech.',
    ][f.step],
    parts: [
      Diagram(
        things: [
          Node('S', 'Sentence (S)', at: P(3, 0), tone: tone('S'), shape: 'round'),
          Node('NP', 'Noun phrase', at: P(1, 2), tone: tone('NP'), shape: 'round'),
          Node('VP', 'Verb phrase', at: P(5, 2), tone: tone('VP'), shape: 'round'),
          Node('det1', 'The', at: P(0, 4), tone: tone('det1'), shape: 'round',
              sub: f.step == 3 ? 'determiner' : null),
          Node('n1', 'cat', at: P(2, 4), tone: tone('n1'), shape: 'round',
              sub: f.step == 3 ? 'noun' : null),
          Node('v', 'chased', at: P(4, 4), tone: tone('v'), shape: 'round',
              sub: f.step == 3 ? 'verb' : null),
          Node('np2', 'Noun phrase', at: P(6.5, 4), tone: tone('np2'), shape: 'round'),
          Node('det2', 'the', at: P(5.8, 6), tone: tone('det2'), shape: 'round',
              sub: f.step == 3 ? 'determiner' : null),
          Node('n2', 'mouse', at: P(7.2, 6), tone: tone('n2'), shape: 'round',
              sub: f.step == 3 ? 'noun' : null),
        ],
        links: [
          Link('S', 'NP', style: 'line', tone: 'muted'),
          Link('S', 'VP', style: 'line', tone: 'muted'),
          Link('NP', 'det1', style: 'line', tone: 'muted'),
          Link('NP', 'n1', style: 'line', tone: 'muted'),
          Link('VP', 'v', style: 'line', tone: 'muted'),
          Link('VP', 'np2', style: 'line', tone: 'muted'),
          Link('np2', 'det2', style: 'line', tone: 'muted'),
          Link('np2', 'n2', style: 'line', tone: 'muted'),
        ],
      ),
    ],
    values: [Value('Words', 5)],
  );
}