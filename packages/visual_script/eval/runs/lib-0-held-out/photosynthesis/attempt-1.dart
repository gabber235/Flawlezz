import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Photosynthesis in a leaf',
  steps: ['Sunlight', 'Water from the roots', 'Carbon dioxide from the air', 'Sugar and oxygen'],
  look: 'sky',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';
  final caption = [
    'Sunlight supplies the energy that drives photosynthesis.',
    'Water travels up from the roots to the leaf.',
    'Carbon dioxide enters the leaf from the air through its pores.',
    'The leaf turns these inputs into sugar, which the plant stores or uses, and releases oxygen.',
  ][f.step];
  return Scene(
    caption: caption,
    parts: [
      Diagram(
        things: [
          Prop('sun', 'sun', label: 'Sunlight', at: P(0, 0), size: 1.2, tone: hi(0)),
          Prop('co2', 'cloud', label: 'CO₂ from air', at: P(0, 2), size: 1.2, tone: hi(2)),
          Prop('water', 'drop', label: 'Water from roots', at: P(0, 4), size: 1.2, tone: hi(1)),
          Prop('leaf', 'leaf', label: 'Leaf', at: P(3, 2), size: 2.5, tone: 'main'),
          if (f.step == 3) Prop('sugar', 'box', label: 'Sugar', at: P(6, 0.8), size: 1.2, tone: 'good'),
          if (f.step == 3) Prop('o2', 'cloud', label: 'Oxygen (O₂)', at: P(6, 3.2), size: 1.2, tone: 'good'),
        ],
        links: [
          Link('sun', 'leaf', label: 'light'),
          Link('co2', 'leaf', label: 'CO₂'),
          Link('water', 'leaf', label: 'water', bend: 0.2),
          if (f.step == 3) Link('leaf', 'sugar', label: 'sugar', tone: 'good'),
          if (f.step == 3) Link('leaf', 'o2', label: 'O₂', tone: 'good'),
        ],
        tokens: [
          if (f.step == 0) Token('ray', 'sun', 'leaf', label: 'light', tone: 'accent'),
          if (f.step == 1) Token('h2o', 'water', 'leaf', label: 'H₂O', tone: 'accent'),
          if (f.step == 2) Token('co2', 'co2', 'leaf', label: 'CO₂', tone: 'accent'),
          if (f.step == 3) Token('sug', 'leaf', 'sugar', label: 'sugar', tone: 'good'),
          if (f.step == 3) Token('oxy', 'leaf', 'o2', label: 'O₂', tone: 'good'),
        ],
      ),
    ],
    values: [
      Value('Inputs shown', '${f.step < 3 ? f.step + 1 : 3} of 3'),
    ],
  );
}