import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Present tense of hablar',
  steps: ['The stem', 'yo', 'tú', 'él, ella, usted', 'nosotros', 'vosotros', 'ellos, ellas, ustedes'],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;
  const forms = ['habl-', 'hablo', 'hablas', 'habla', 'hablamos', 'habláis', 'hablan'];
  const endings = ['', '-o', '-as', '-a', '-amos', '-áis', '-an'];
  const people = ['', 'yo', 'tú', 'él, ella, usted', 'nosotros', 'vosotros', 'ellos, ellas, ustedes'];
  const captions = [
    'The stem habl- stays the same in every form.',
    'With yo, the ending is -o: hablo.',
    'With tú, the ending is -as: hablas.',
    'With él, ella and usted, the ending is -a: habla.',
    'With nosotros, the ending is -amos: hablamos.',
    'With vosotros, the ending is -áis: habláis.',
    'With ellos, ellas and ustedes, the ending is -an: hablan.',
  ];

  final stemAt = s == 0 ? P(1.5, 2.5) : P(0, 2.5);

  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: <Thing>[
          Node('stem', 'habl-', at: stemAt, tone: 'main', sub: 'stem'),
          if (s > 0) Node('person', people[s], at: P(1.5, 0), tone: 'other', sub: 'person'),
          if (s > 0) Node('ending', endings[s], at: P(3, 2.5), tone: 'accent', sub: 'ending'),
          if (s > 0) Node('form', forms[s], at: P(1.5, 4.2), tone: 'good', sub: 'verb form'),
        ],
        links: <Link>[
          if (s > 0) Link('stem', 'form'),
          if (s > 0) Link('ending', 'form', tone: 'accent'),
          if (s > 0) Link('person', 'form'),
        ],
      ),
    ],
    values: s == 0
        ? [Value('Infinitive', 'hablar')]
        : [Value('Ending', endings[s]), Value('Person', people[s])],
  );
}