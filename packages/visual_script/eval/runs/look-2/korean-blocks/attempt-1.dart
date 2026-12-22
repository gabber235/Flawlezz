import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Korean syllable blocks',
  steps: ['Loose letters', 'Build 한', 'Build 글', 'Two blocks'],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;
  final loose = {
    'h': P(0, 4), 'a': P(2, 4), 'n': P(4, 4),
    'g': P(6, 4), 'eu': P(8, 4), 'l': P(10, 4),
  };
  final han = {'h': P(1, 1), 'a': P(2.2, 1.1), 'n': P(1.6, 2.3)};
  final geul = {'g': P(7, 1), 'eu': P(8.2, 1.1), 'l': P(7.6, 2.3)};
  final jamo = {'h': 'ㅎ', 'a': 'ㅏ', 'n': 'ㄴ', 'g': 'ㄱ', 'eu': 'ㅡ', 'l': 'ㄹ'};
  final sounds = {'h': 'h', 'a': 'a', 'n': 'n', 'g': 'g', 'eu': 'eu', 'l': 'l'};

  P posOf(String id) {
    if (s >= 1 && han.containsKey(id)) return han[id]!;
    if (s >= 2 && geul.containsKey(id)) return geul[id]!;
    return loose[id]!;
  }

  String toneOf(String id) =>
      ((s == 1 && han.containsKey(id)) || (s == 2 && geul.containsKey(id)))
          ? 'accent'
          : 'main';

  final blobs = [
    if (s >= 1)
      Blob('han', label: 'Syllable 한', at: P(1.6, 1.6), w: 3, h: 3, tone: 'other'),
    if (s >= 2)
      Blob('geul', label: 'Syllable 글', at: P(7.6, 1.6), w: 3, h: 3, tone: 'other'),
  ];

  final letters = [
    for (final id in jamo.keys)
      Node(id, jamo[id]!, sub: sounds[id], at: posOf(id), tone: toneOf(id), shape: 'round'),
  ];

  return Scene(
    caption: [
      'Korean letters are written as jamo: consonants and vowels.',
      '한 stacks ㅎ at the top left, ㅏ to its right, and ㄴ underneath.',
      '글 stacks ㄱ at the top left, ㅡ to its right, and ㄹ underneath.',
      'Each syllable block is read as one unit, with its letters in this order.',
    ][s],
    parts: [
      Diagram(things: [...blobs, ...letters]),
    ],
    values: [Value('Blocks', [0, 1, 1, 2][s])],
  );
}