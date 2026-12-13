import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Conjugating hablar',
  steps: ['The stem', 'First person', 'Second person', 'Third person', 'Plural forms'],
  look: 'studio',
);

Scene frame(Frame f) {
  final endings = ['-o', '-as', '-a', '-amos', '-áis', '-an'];
  final forms = ['hablo', 'hablas', 'habla', 'hablamos', 'habláis', 'hablan'];
  final people = ['yo', 'tú', 'él / ella', 'nosotros', 'vosotros', 'ellos'];
  final captions = [
    'The stem habl- stays the same in every form.',
    'With yo, the ending is -o: hablo.',
    'With tú, the ending is -as: hablas.',
    'With él or ella, the ending is -a: habla.',
    'The plural forms add -amos, -áis and -an to the same stem.',
  ];
  final shown = f.step == 0 ? 0 : (f.step == 4 ? 6 : f.step);

  bool visible(int i) => f.step == 0 || f.step == 4 || i == f.step - 1;
  bool highlighted(int i) => f.step == 4 ? i >= 3 : i == f.step - 1;

  final things = <Node>[Node('stem', 'habl-', at: P(0, 0), tone: 'main')];
  final links = <Link>[];
  for (var i = 0; i < 6; i++) {
    if (!visible(i)) continue;
    final id = 'f$i';
    things.add(Node(id, forms[i],
        sub: people[i],
        at: P(i * 1.4 - 3.5, 2.2),
        tone: highlighted(i) ? 'accent' : 'main'));
    links.add(Link('stem', id,
        label: endings[i],
        tone: f.step == 0 ? 'muted' : 'accent'));
  }

  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(things: things, links: links, layout: 'row'),
    ],
    values: [
      Value('Stem', 'habl-'),
      Value('Forms shown', shown),
    ],
  );
}