import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Phases of the Moon',
  steps: ['New moon', 'First quarter', 'Full moon', 'Last quarter'],
  look: 'space',
);

Scene frame(Frame f) {
  final moonAt = [P(3.2, 2), P(4, 0.8), P(5.2, 2), P(4, 3.2)][f.step];
  final view = ['Dark', 'Right half lit', 'Fully lit', 'Left half lit'][f.step];
  final lit = ['0%', '50%', '100%', '50%'][f.step];
  final captions = [
    'The Moon sits between the Sun and Earth, so its lit side faces away from us.',
    'The Moon has moved a quarter of the way round. We see half of its lit side.',
    'The Moon is on the far side of Earth from the Sun, so we see all of its lit face.',
    'The Moon has moved to the other quarter. We see the left half lit.',
  ];
  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(
        things: <Thing>[
          Prop('sun', 'sun', label: 'Sun', at: P(0, 2), size: 2),
          Prop('earth', 'planet', label: 'Earth', at: P(4, 2), size: 1.6, tone: 'main'),
          Prop('moon', 'moon', label: 'Moon', at: moonAt, size: 0.9, tone: 'accent'),
          Node('view', view, sub: 'seen from Earth', shape: 'round', at: P(7.4, 2), tone: 'good'),
        ],
        links: [
          Link('sun', 'earth', label: 'sunlight', style: 'dashed'),
          Link('earth', 'view', style: 'line'),
        ],
      ),
    ],
    values: [
      Value('Moon', ['New', 'First quarter', 'Full', 'Last quarter'][f.step]),
      Value('Lit part seen', lit),
    ],
  );
}