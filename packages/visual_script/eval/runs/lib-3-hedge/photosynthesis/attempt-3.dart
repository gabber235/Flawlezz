import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Photosynthesis in a leaf',
  steps: ['Sunlight in', 'Water in', 'Carbon dioxide in', 'Sugar and oxygen out'],
  look: 'sky',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';
  final caption = [
    'Light energy from the sun drives the reaction inside the leaf.',
    'Water travels up from the roots to the leaf.',
    'Carbon dioxide enters the leaf from the air through small pores.',
    'The leaf makes sugar, which it stores or uses, and releases oxygen.',
  ][f.step];
  return Scene(
    caption: caption,
    parts: [
      Diagram(
        things: [
          Prop('sun', 'sun', label: 'Sunlight', at: P(-2.5, -1.5), size: 1.1, tone: hi(0)),
          Prop('leaf', 'leaf', label: 'Leaf', at: P(0, 0), size: 2.8, tone: 'main'),
          Prop('water', 'drop', label: 'Water', at: P(-2.5, 1.8), size: 1, tone: hi(1)),
          Prop('air', 'cloud', label: 'Air', at: P(2.8, -1.6), size: 1.1, tone: 'muted'),
          Node('co2', 'CO2', shape: 'pill', at: P(2.8, 0.4), tone: hi(2)),
          if (f.step == 3) Node('sugar', 'Sugar', sub: 'glucose', shape: 'round', at: P(4.4, 2.6), tone: 'good'),
          if (f.step == 3) Atom('o1', 'O', at: P(-1.2, -2.2), tone: 'good'),
          if (f.step == 3) Atom('o2', 'O', at: P(-0.2, -2.2), tone: 'good'),
        ],
        links: [
          Link('sun', 'leaf'),
          Link('water', 'leaf', bend: 0.2),
          Link('co2', 'leaf'),
          if (f.step == 3) Link('leaf', 'sugar', bend: 0.2),
          if (f.step == 3) Link('o1', 'o2', style: 'double'),
        ],
        tokens: [
          if (f.step == 0) Token('lightFlow', 'sun', 'leaf', tone: 'accent'),
          if (f.step == 1) Token('waterFlow', 'water', 'leaf', tone: 'accent'),
          if (f.step == 2) Token('co2Flow', 'co2', 'leaf', tone: 'accent'),
          if (f.step == 3) Token('sugarFlow', 'leaf', 'sugar', tone: 'good'),
        ],
      ),
    ],
    values: [
      Value('Inputs', f.step == 0 ? 'light' : f.step == 1 ? 'light + water' : f.step == 2 ? 'light + water + CO2' : 'complete'),
    ],
  );
}