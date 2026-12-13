import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Hablar: present tense',
  steps: ['The stem habl-', 'Yo', 'Tú', 'Él, ella, usted', 'Nosotros', 'Vosotros', 'Ellos, ellas, ustedes'],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;
  const endings = ['o', 'as', 'a', 'amos', 'áis', 'an'];
  const pronouns = ['yo', 'tú', 'él / ella', 'nosotros', 'vosotros', 'ellos'];
  const forms = ['hablo', 'hablas', 'habla', 'hablamos', 'habláis', 'hablan'];
  final active = s - 1; // -1 means the stem alone

  String tone(int i) => i == active ? 'accent' : 'muted';

  return Scene(
    caption: [
      'The stem habl- stays the same; only the ending changes with the person.',
      'Yo: the ending is -o, giving hablo.',
      'Tú: the ending is -as, giving hablas.',
      'Él, ella, usted: the ending is -a, giving habla.',
      'Nosotros: the ending is -amos, giving hablamos.',
      'Vosotros: the ending is -áis, giving habláis.',
      'Ellos, ellas, ustedes: the ending is -an, giving hablan.',
    ][s],
    parts: [
      Diagram(
        things: [
          Node('stem', 'habl-', shape: 'pill', at: P(3.25, 1), tone: 'main'),
          for (var i = 0; i < 6; i++)
            Node('e$i', endings[i], sub: pronouns[i], at: P(i * 1.3, 3), tone: tone(i)),
          Node('word', active < 0 ? 'habl-' : forms[active], shape: 'round', at: P(3.25, 5.2), tone: 'accent'),
        ],
        links: [
          for (var i = 0; i < 6; i++) Link('stem', 'e$i', style: 'line', tone: 'muted'),
          for (var i = 0; i < 6; i++) Link('e$i', 'word', style: 'arrow', tone: tone(i)),
        ],
      ),
    ],
    values: [
      Value('Person', active < 0 ? '—' : pronouns[active]),
      Value('Ending', active < 0 ? 'stem' : '-${endings[active]}'),
    ],
  );
}