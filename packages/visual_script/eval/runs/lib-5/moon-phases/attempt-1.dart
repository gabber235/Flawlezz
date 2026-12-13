import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Phases of the Moon',
  steps: ['New Moon', 'First quarter', 'Full Moon', 'Last quarter'],
  look: 'space',
);

Scene frame(Frame f) {
  final moonAt = [P(2.2, 2), P(3, 0.9), P(3.8, 2), P(3, 3.1)][f.step];
  final seen = ['Almost none', 'Right half', 'Whole face', 'Left half'][f.step];
  final caption = [
    'New Moon: the Moon sits between Earth and the Sun, so its lit side faces away from us.',
    'First quarter: a quarter of the way round, we see the right half of the Moon lit.',
    'Full Moon: the Moon is opposite the Sun, so its whole face is lit.',
    'Last quarter: three quarters of the way round, we see the left half lit.',
  ][f.step];
  return Scene(
    caption: caption,
    parts: [
      Diagram(things: [
        Prop('sun', 'sun', label: 'Sun', at: P(0, 2), size: 1.8, tone: 'muted'),
        Prop('earth', 'planet', label: 'Earth', at: P(3, 2), size: 1.6, tone: 'main'),
        Prop('moon', 'moon', label: 'Moon', at: moonAt, size: 0.9, tone: 'accent'),
      ]),
    ],
    values: [Value('Seen from Earth', seen)],
  );
}