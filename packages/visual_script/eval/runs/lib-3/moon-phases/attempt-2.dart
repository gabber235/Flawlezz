import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Phases of the Moon',
  steps: ['New moon', 'First quarter', 'Full moon', 'Last quarter'],
  look: 'space',
);

Scene frame(Frame f) {
  final moonAt = [P(2.1, 2), P(3, 3), P(4, 2), P(3, 1)][f.step];
  final phase = ['New moon', 'First quarter', 'Full moon', 'Last quarter'][f.step];
  final litPct = [0, 50, 100, 50][f.step];
  final view = ['Mostly dark', 'Half lit', 'Fully lit', 'Half lit'][f.step];
  final caption = [
    'New moon: the Moon is between Earth and the Sun, so its lit side faces away from us.',
    'First quarter: a quarter of the way round its orbit, we see half of the Moon lit.',
    'Full moon: the Moon is opposite the Sun, so its whole lit side faces Earth.',
    'Last quarter: three quarters of the way round, we again see half of the Moon lit.',
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      Diagram(
        things: [
          Prop('sun', 'sun', label: 'Sun', at: P(0, 2), size: 2, tone: 'other'),
          Prop('earth', 'planet', label: 'Earth', at: P(3, 2), size: 1.4, tone: 'main'),
          Prop('moon', 'moon', label: 'Moon', at: moonAt, size: 0.9, tone: 'accent'),
          Node('view', 'Seen from Earth', sub: view, at: P(3, 4.2), tone: 'accent'),
        ],
        links: [
          Link('sun', 'earth', label: 'sunlight', style: 'dashed', tone: 'other', bend: 0.4),
          Link('earth', 'moon', style: 'dashed'),
        ],
      ),
    ],
    values: [
      Value('Phase', phase),
      Value('Lit side seen', litPct, unit: '%'),
    ],
  );
}