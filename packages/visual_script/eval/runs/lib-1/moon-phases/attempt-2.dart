import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Phases of the Moon',
  steps: ['New moon', 'First quarter', 'Full moon', 'Last quarter'],
  look: 'space',
);

Scene frame(Frame f) {
  final moonAt = [P(3.6, 2), P(2, 0.4), P(0.4, 2), P(2, 3.6)][f.step];
  final names = ['New moon', 'First quarter', 'Full moon', 'Last quarter'];
  final seen = ['Dark', 'Right half lit', 'Fully lit', 'Left half lit'][f.step];
  final captions = [
    'The Moon is between the Sun and Earth, so its lit side faces away from us.',
    'The Moon is a quarter of the way round. We see its right half lit.',
    'The Moon is on the far side of Earth from the Sun, so we see the whole lit face.',
    'The Moon is three quarters of the way round. We see its left half lit.',
  ];
  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(
        things: [
          Prop('sun', 'sun', label: 'Sun', at: P(7, -1.5), size: 1.6, tone: 'other'),
          Prop('earth', 'planet', label: 'Earth', at: P(2, 2), size: 1.4, tone: 'main'),
          Prop('moon', 'moon', label: names[f.step], at: moonAt, size: 0.8, tone: 'accent'),
        ],
        links: [
          Link('sun', 'moon', label: 'sunlight', style: 'dashed', tone: 'other'),
        ],
      ),
    ],
    values: [Value('Seen from Earth', seen)],
  );
}