import 'dart:math';
import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Phases of the Moon',
  steps: ['New moon', 'First quarter', 'Full moon', 'Last quarter'],
  look: 'space',
);

Scene frame(Frame f) {
  final s = f.step;
  String hi(int i) => s == i ? 'accent' : 'main';
  final moonAt = [P(2.2, 0), P(0, -2.2), P(-2.2, 0), P(0, 2.2)][s];

  final disk = <P>[for (var i = 0; i <= 40; i++) P(cos(i * 2 * pi / 40), sin(i * 2 * pi / 40))];
  final rightHalf = <P>[for (var i = 0; i <= 20; i++) P(cos(-pi / 2 + i * pi / 20), sin(-pi / 2 + i * pi / 20))];
  final leftHalf = <P>[for (var i = 0; i <= 20; i++) P(cos(pi / 2 + i * pi / 20), sin(pi / 2 + i * pi / 20))];

  return Scene(
    caption: [
      'At new moon the Moon is between Earth and the Sun, so its lit side faces away from us.',
      'A week later the Moon is a quarter of the way round, and we see its right half lit.',
      'At full moon the Moon is on the far side of Earth from the Sun, so the whole lit face shows.',
      'A week after that we see the left half lit as the Moon moves back toward new.',
    ][s],
    parts: [
      Diagram(
        things: [
          Prop('sun', 'sun', label: 'Sun', at: P(8, 0), size: 2.4, tone: 'other'),
          Prop('earth', 'globe', label: 'Earth', at: P(0, 0), size: 1.4, tone: 'main'),
          Prop('moon', 'moon', label: 'Moon', at: moonAt, size: 0.9, tone: hi(s)),
        ],
        links: [Link('sun', 'earth', label: 'sunlight', style: 'dashed', tone: 'other')],
      ),
      Chart(
        x: Axis('', -1.2, 1.2),
        y: Axis('', -1.2, 1.2),
        lines: <Line>[
          Line('outline', disk, tone: 'muted'),
          if (s == 1) Line('lit', rightHalf, tone: 'accent', fill: true),
          if (s == 2) Line('lit', disk, tone: 'accent', fill: true),
          if (s == 3) Line('lit', leftHalf, tone: 'accent', fill: true),
        ],
      ),
    ],
    values: [
      Value('Seen from Earth', ['Almost dark', 'Right half lit', 'Fully lit', 'Left half lit'][s]),
    ],
  );
}