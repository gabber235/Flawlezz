import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Photosynthesis in a leaf',
  steps: ['Sunlight', 'Water', 'Carbon dioxide', 'Sugar and oxygen'],
  look: 'sky',
);

Scene frame(Frame f) {
  final s = f.step;
  String hi(int i) => s == i ? 'accent' : 'main';
  final caption = [
    'Sunlight supplies the energy that drives photosynthesis.',
    'Water travels up from the roots to the leaf.',
    'Carbon dioxide enters the leaf from the air through its pores.',
    'The leaf makes sugar, which the plant uses and stores, and releases oxygen.',
  ][s];
  return Scene(
    caption: caption,
    parts: [
      Diagram(
        things: [
          Prop('leaf', 'leaf', label: 'Leaf', at: P(3, 2), size: 3, tone: 'main'),
          Prop('sun', 'sun', label: 'Sunlight', at: P(0, 0), tone: hi(0)),
          Prop('drop', 'drop', label: 'Water', at: P(3, 5), tone: hi(1)),
          Prop('air', 'cloud', label: 'CO2', at: P(0, 4), tone: hi(2)),
          if (s == 3) Node('sugar', 'Sugar', shape: 'pill', at: P(7, 1), tone: 'good'),
          if (s == 3) Node('o2', 'Oxygen', shape: 'pill', at: P(7, 3), tone: 'good'),
        ],
        links: [
          Link('sun', 'leaf', label: 'light'),
          Link('drop', 'leaf', label: 'water'),
          Link('air', 'leaf', label: 'CO2'),
          if (s == 3) Link('leaf', 'sugar', label: 'sugar'),
          if (s == 3) Link('leaf', 'o2', label: 'oxygen'),
        ],
        tokens: [
          if (s == 0) Token('t0', 'sun', 'leaf', label: 'light', tone: 'accent'),
          if (s == 1) Token('t1', 'drop', 'leaf', label: 'water', tone: 'accent'),
          if (s == 2) Token('t2', 'air', 'leaf', label: 'CO2', tone: 'accent'),
        ],
      ),
    ],
  );
}