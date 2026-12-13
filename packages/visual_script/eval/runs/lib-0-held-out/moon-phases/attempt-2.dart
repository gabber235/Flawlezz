import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Phases of the Moon',
  steps: ['New moon', 'First quarter', 'Full moon', 'Last quarter'],
  look: 'space',
);

Scene frame(Frame f) {
  final moonAt = [P(1.4, 2), P(3, 0.4), P(4.6, 2), P(3, 3.6)][f.step];
  final seen = ['Dark, no light', 'Right half lit', 'Whole face lit', 'Left half lit'][f.step];
  return Scene(
    caption: [
      'The Sun lights half of the Moon. At new moon, the lit side faces away from Earth.',
      'The Moon is a quarter of the way around Earth. We see half of its lit side.',
      'The Moon is opposite the Sun. The whole lit side faces Earth.',
      'The Moon is three quarters of the way around Earth. We see the other half of the lit side.',
    ][f.step],
    parts: [
      Diagram(
        things: [
          Prop('sun', 'sun', label: 'Sun', at: P(0, 2), size: 1.6, tone: 'other'),
          Prop('earth', 'planet', label: 'Earth', at: P(3, 2), size: 1.4, tone: 'main'),
          Prop('moon', 'moon', label: 'Moon', at: moonAt, size: 0.8, tone: 'accent'),
        ],
        links: [
          Link('sun', 'earth', label: 'sunlight', style: 'arrow', tone: 'other', bend: 0.5),
          Link('earth', 'moon', style: 'dashed', tone: 'muted'),
        ],
      ),
    ],
    values: [Value('We see', seen)],
  );
}