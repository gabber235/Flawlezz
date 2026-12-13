import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Korean syllable blocks',
  steps: ['Three jamo make 한', 'Three jamo make 글', 'Two blocks: 한글'],
  look: 'studio',
);

Scene frame(Frame f) {
  final step = f.step;
  final lift = switch (step) {
    0 => [1, 2, 3],
    1 => [4, 5, 6],
    _ => [1, 2, 3, 4, 5, 6],
  };
  final labels = switch (step) {
    0 => ['ㅎ', 'ㅏ', 'ㄴ'],
    1 => ['ㄱ', 'ㅡ', 'ㄹ'],
    _ => ['ㅎ', 'ㅏ', 'ㄴ', 'ㄱ', 'ㅡ', 'ㄹ'],
  };
  final tone = step == 2 ? 'main' : 'accent';

  return Scene(
    caption: [
      'ㅎ, ㅏ and ㄴ join into the single syllable block 한.',
      'ㄱ, ㅡ and ㄹ join into the single syllable block 글.',
      'Each block is one syllable, so 한글 is two blocks. The divider marks the boundary.',
    ][step],
    parts: [
      Diagram(things: [
        Subject(
          'r',
          'letter-tile-rack',
          at: P(0, 0),
          size: 3.5,
          spots: [
            for (var i = 0; i < labels.length; i++)
              Spot('tile${i + 1}', label: labels[i], tone: tone),
            Spot('lifted', label: ['한', '글', '한글'][step], tone: 'good'),
          ],
          params: [
            for (var i = 1; i <= 8; i++)
              Param('lift$i', lift.contains(i) ? 1 : 0),
            if (step == 2) Param('gap3', 1),
          ],
        ),
      ]),
    ],
    values: [
      Value('Letters per block', 3),
      Value('Blocks', [1, 1, 2][step]),
    ],
  );
}