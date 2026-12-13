import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Phases of the Moon',
  steps: ['New moon', 'First quarter', 'Full moon', 'Last quarter'],
  look: 'space',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';
  final moonAt = [P(2.0, 2.0), P(3.0, 0.9), P(4.2, 2.0), P(3.0, 3.1)][f.step];
  final seen = [
    'Dark: the lit side faces away from us',
    'Right half lit',
    'Whole face lit',
    'Left half lit',
  ][f.step];
  return Scene(
    caption: [
      'The Moon is between the Sun and the Earth, so its lit side faces away from us.',
      'The Moon has moved a quarter of the way around the Earth. We see half of its lit face.',
      'The Earth is between the Sun and the Moon, so the whole lit face points at us.',
      'The Moon has moved on to the far side of the Earth. We see the other half lit.',
    ][f.step],
    parts: [
      Diagram(things: [
        Prop('sun', 'sun', label: 'Sun', at: P(-0.8, 2.0), size: 2.2, tone: 'other'),
        Prop('earth', 'globe', label: 'Earth', at: P(3.0, 2.0), size: 1.4, tone: hi(9)),
        Prop('moon', 'moon', label: 'Moon', at: moonAt, size: 0.8, tone: 'accent'),
      ], links: [
        Link('sun', 'earth', label: 'sunlight', style: 'dashed', tone: 'other'),
        Link('earth', 'moon', style: 'dashed', tone: 'muted'),
      ]),
    ],
    values: [Value('Seen from Earth', seen)],
  );
}