import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Conjugating hablar',
  steps: ['The stem', 'Yo', 'Tú', 'Él, ella, usted', 'Nosotros', 'Vosotros', 'Ellos, ellas, ustedes'],
  look: 'studio',
);

Scene frame(Frame f) {
  const endings = ['-o', '-as', '-a', '-amos', '-áis', '-an'];
  const pronouns = ['yo', 'tú', 'él / ella / usted', 'nosotros', 'vosotros', 'ellos / ellas / ustedes'];
  const forms = ['hablo', 'hablas', 'habla', 'hablamos', 'habláis', 'hablan'];
  const captions = [
    'The stem habl- stays the same in every form.',
    'For yo, the ending is -o: hablo.',
    'For tú, the ending is -as: hablas.',
    'For él, ella and usted, the ending is -a: habla.',
    'For nosotros, the ending is -amos: hablamos.',
    'For vosotros, the ending is -áis: habláis.',
    'For ellos, ellas and ustedes, the ending is -an: hablan.',
  ];
  final i = f.step - 1;
  final on = f.step > 0;

  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(
        things: [
          Node('stem', 'habl-', sub: 'stem stays', at: P(0, 0), tone: 'main', shape: 'round'),
          if (on) Node('who', pronouns[i], at: P(1.6, -1.4), tone: 'accent', shape: 'pill'),
          if (on) Node('ending', endings[i], at: P(1.6, 0), tone: 'accent', shape: 'box'),
          if (on) Node('form', forms[i], sub: 'present tense', at: P(3.2, 0), tone: 'good', shape: 'round'),
        ],
        links: [
          if (on) Link('stem', 'ending', style: 'line'),
          if (on) Link('ending', 'form', style: 'arrow'),
          if (on) Link('who', 'form', style: 'dashed'),
        ],
      ),
    ],
    values: [
      Value('Stem', 'habl-'),
      Value('Ending', on ? endings[i] : 'none yet'),
    ],
  );
}