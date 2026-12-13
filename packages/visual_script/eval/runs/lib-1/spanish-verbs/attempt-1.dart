import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Present tense of hablar',
  steps: ['The stem', 'The endings', 'All six forms'],
  look: 'studio',
);

Scene frame(Frame f) {
  final forms = ['hablo', 'hablas', 'habla', 'hablamos', 'habláis', 'hablan'];
  final endings = ['-o', '-as', '-a', '-amos', '-áis', '-an'];
  final pronouns = ['yo', 'tú', 'él / ella / usted', 'nosotros', 'vosotros', 'ellos / ustedes'];
  final positions = [P(0, 0), P(2.4, 0), P(4.8, 0), P(0, 4), P(2.4, 4), P(4.8, 4)];
  final captions = [
    'The stem habl- stays the same in every form.',
    'The ending changes with the person: yo takes -o, tú takes -as.',
    'Each person has its own ending on the same stem.',
  ];

  final things = <Thing>[
    Node('stem', 'habl-', at: P(2.4, 2), tone: f.step == 0 ? 'accent' : 'main'),
  ];
  final links = <Link>[];

  if (f.step >= 1) {
    for (var i = 0; i < 6; i++) {
      final tone = f.step == 2 ? 'good' : (i < 2 ? 'accent' : 'muted');
      things.add(Node('f$i', forms[i], sub: pronouns[i], at: positions[i], tone: tone));
      links.add(Link('stem', 'f$i', label: endings[i], tone: tone));
    }
  }

  return Scene(
    caption: captions[f.step],
    parts: [Diagram(things: things, links: links)],
    values: [
      Value('Stem', 'habl-'),
      Value('Forms', f.step == 0 ? 'none yet' : '6 forms'),
    ],
  );
}