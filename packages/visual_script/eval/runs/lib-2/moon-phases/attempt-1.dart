import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Phases of the Moon',
  steps: ['New moon', 'First quarter', 'Full moon', 'Last quarter'],
  look: 'space',
);

Scene frame(Frame f) {
  final moonAt = [P(2.2, 2), P(3.2, 0.6), P(4.4, 2), P(3.2, 3.4)][f.step];
  final lit = ['Almost none', 'Right half', 'Whole face', 'Left half'][f.step];
  return Scene(
    caption: [
      'The Moon is between the Earth and the Sun, so its lit side faces away from us.',
      'The Moon is a quarter of the way around its orbit, and we see its right half lit.',
      'The Earth is between the Sun and the Moon, so we see the whole lit face.',
      'The Moon is three quarters of the way around, and we see its left half lit.',
    ][f.step],
    parts: [
      Diagram(
        things: [
          Prop('sun', 'sun', label: 'Sun', at: P(-0.5, 2), size: 2.2, tone: 'other'),
          Prop('earth', 'planet', label: 'Earth', at: P(3.2, 2), size: 1.8, tone: 'main'),
          Prop('moon', 'moon', label: 'Moon', at: moonAt, size: 1, tone: 'accent'),
        ],
        links: [
          Link('moon', 'earth', style: 'dashed', tone: 'muted'),
        ],
      ),
    ],
    values: [
      Value('Lit part seen', lit),
      Value('Step', '${f.step + 1} of 4'),
    ],
  );
}