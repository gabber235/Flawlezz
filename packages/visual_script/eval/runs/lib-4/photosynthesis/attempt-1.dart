import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Photosynthesis in a leaf',
  steps: ['Sunlight', 'Water', 'Carbon dioxide', 'Sugar and oxygen'],
  look: 'sky',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';
  final captions = [
    'Sunlight falls on the leaf and supplies the energy for photosynthesis.',
    'Water travels up from the roots to the leaf.',
    'Carbon dioxide enters the leaf from the air through small pores.',
    'The leaf makes sugar, which feeds the plant, and releases oxygen into the air.',
  ];
  final done = f.step == 3;
  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(
        things: [
          Prop('sun', 'sun', label: 'Sunlight', at: P(0, 0), size: 1.4, tone: hi(0)),
          Prop('leaf', 'leaf', label: 'Leaf', at: P(3, 2), size: 3, tone: done ? 'good' : 'main'),
          Prop('roots', 'tree', label: 'Roots', at: P(3, 4.6), size: 1.2, tone: hi(1)),
          Prop('air', 'cloud', label: 'Air (CO2)', at: P(6, 0), size: 1.4, tone: hi(2)),
          if (done) Prop('sugar', 'box', label: 'Sugar', at: P(0.4, 4.4), size: 1.2, tone: 'good'),
          if (done) Prop('oxy', 'cloud', label: 'Oxygen', at: P(6, 4), size: 1.2, tone: 'good'),
        ],
        links: [
          if (f.step >= 0) Link('sun', 'leaf', tone: hi(0) == 'accent' ? 'accent' : 'muted'),
          if (f.step >= 1) Link('roots', 'leaf', label: 'water', bend: 0.2, tone: hi(1) == 'accent' ? 'accent' : 'muted'),
          if (f.step >= 2) Link('air', 'leaf', label: 'CO2', bend: 0.2, tone: hi(2) == 'accent' ? 'accent' : 'muted'),
          if (done) Link('leaf', 'sugar', label: 'sugar', tone: 'good'),
          if (done) Link('leaf', 'oxy', label: 'oxygen', tone: 'good'),
        ],
        tokens: [
          if (f.step >= 0) Token('light', 'sun', 'leaf', label: 'light', tone: 'accent'),
          if (f.step >= 1) Token('water', 'roots', 'leaf', label: 'H2O', tone: 'other'),
          if (f.step >= 2) Token('co2', 'air', 'leaf', label: 'CO2', tone: 'other'),
        ],
      ),
    ],
    values: [
      Value('Inputs', f.step.clamp(0, 3) >= 2 ? '3 of 3' : '${f.step + 1} of 3'),
      if (done) Value('Products', 'sugar, O2'),
    ],
  );
}