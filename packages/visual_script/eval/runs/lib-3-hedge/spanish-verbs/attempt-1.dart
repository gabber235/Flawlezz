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
  const persons = ['', 'yo', 'tú', 'él / ella', 'nosotros', 'vosotros', 'ellos / ellas'];
  const endings = ['', '-o', '-as', '-a', '-amos', '-áis', '-an'];
  const forms = ['hablar', 'hablo', 'hablas', 'habla', 'hablamos', 'habláis', 'hablan'];
  const captions = [
    'The stem habl- stays the same in every form of hablar.',
    'For yo, the ending -o is added to the stem: hablo.',
    'For tú, the ending -as is added to the stem: hablas.',
    'For él, ella and usted, the ending -a is added: habla.',
    'For nosotros, the ending -amos is added: hablamos.',
    'For vosotros, the ending -áis is added: habláis.',
    'For ellos, ellas and ustedes, the ending -an is added: hablan.',
  ];
  final i = f.step;
  final hasEnding = i > 0;

  return Scene(
    caption: captions[i],
    parts: [
      Diagram(
        things: <Thing>[
          Node('stem', 'habl-', sub: 'stem', at: P(0, 1.2), tone: 'good'),
          if (hasEnding) Node('end', endings[i], sub: 'ending', at: P(2, 1.2), tone: 'accent'),
          Node('word', forms[i], sub: hasEnding ? '' : 'infinitive', at: P(1, 2.6), shape: 'pill', tone: 'main'),
          if (hasEnding) Node('who', persons[i], at: P(1, 0), tone: 'other'),
        ],
        links: <Link>[
          Link('stem', 'word', label: 'keeps'),
          if (hasEnding) Link('end', 'word', label: 'adds'),
          if (hasEnding) Link('who', 'word', style: 'dashed'),
        ],
      ),
    ],
    values: [
      Value('Stem', 'habl-'),
      Value('Ending', hasEnding ? endings[i] : '—'),
      Value('Form', forms[i]),
    ],
  );
}