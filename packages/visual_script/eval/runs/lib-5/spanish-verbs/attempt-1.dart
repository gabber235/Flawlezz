import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Present tense of hablar',
  steps: [
    'The stem',
    'yo',
    'tú',
    'él, ella, usted',
    'nosotros',
    'vosotros',
    'ellos, ellas, ustedes',
  ],
  look: 'studio',
);

Scene frame(Frame f) {
  final endings = ['-o', '-as', '-a', '-amos', '-áis', '-an'];
  final persons = ['yo', 'tú', 'él / ella / usted', 'nosotros', 'vosotros', 'ellos / ustedes'];
  final forms = ['hablo', 'hablas', 'habla', 'hablamos', 'habláis', 'hablan'];
  final pos = [P(0, 0), P(2, 0), P(4, 0), P(0, 4), P(2, 4), P(4, 4)];
  final captions = [
    'Hablar keeps the stem habl- in every form.',
    'With yo, the ending is -o: hablo.',
    'With tú, the ending is -as: hablas.',
    'With él, ella and usted, the ending is -a: habla.',
    'With nosotros, the ending is -amos: hablamos.',
    'With vosotros, the ending is -áis: habláis.',
    'With ellos, ellas and ustedes, the ending is -an: hablan.',
  ];
  final active = f.step - 1;

  final things = <Thing>[
    Node('stem', 'habl-', sub: 'stem stays',
        at: P(2, 2), shape: 'pill', tone: f.step == 0 ? 'accent' : 'main'),
  ];
  final links = <Link>[];
  for (var i = 0; i < 6; i++) {
    final on = i == active;
    things.add(Node('e$i', endings[i], sub: persons[i],
        at: pos[i], shape: 'round', tone: on ? 'accent' : 'muted'));
    links.add(Link('stem', 'e$i', tone: on ? 'accent' : 'muted'));
  }

  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(things: things, links: links),
    ],
    values: [
      Value('Stem', 'habl-'),
      Value('Form', f.step == 0 ? 'habl-' : forms[active]),
    ],
  );
}