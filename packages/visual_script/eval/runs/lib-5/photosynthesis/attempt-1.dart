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
    'The leaf combines water and carbon dioxide into sugar, and releases oxygen.',
  ];
  final done = f.step == 3;
  final tokens = <Token>[
    if (f.step == 0) Token('light', 'sun', 'leaf', label: 'light', tone: 'accent'),
    if (f.step == 1) Token('water', 'drop', 'leaf', label: 'H2O', tone: 'other'),
    if (f.step == 2) Token('co2', 'air', 'leaf', label: 'CO2', tone: 'other'),
    if (done) Token('sugarout', 'leaf', 'sugar', label: 'sugar', tone: 'good'),
    if (done) Token('o2out', 'leaf', 'oxygen', label: 'O2', tone: 'good'),
  ];
  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(
        things: [
          Prop('sun', 'sun', label: 'Sunlight', at: P(0, 0), size: 1.2, tone: hi(0)),
          Prop('drop', 'drop', label: 'Water', at: P(0, 2.6), size: 1.1, tone: hi(1)),
          Prop('air', 'cloud', label: 'Air (CO2)', at: P(0, 4.8), size: 1.2, tone: hi(2)),
          Prop('leaf', 'leaf', label: 'Leaf', at: P(3, 2.4), size: 3, tone: done ? 'good' : 'main'),
          if (done) Node('sugar', 'Sugar', at: P(6, 1), tone: 'good'),
          if (done) Node('oxygen', 'Oxygen', at: P(6, 3.8), tone: 'good'),
        ],
        links: [
          Link('sun', 'leaf', tone: f.step == 0 ? 'accent' : 'muted'),
          Link('drop', 'leaf', tone: f.step == 1 ? 'accent' : 'muted'),
          Link('air', 'leaf', tone: f.step == 2 ? 'accent' : 'muted'),
          if (done) Link('leaf', 'sugar', label: 'sugar', tone: 'good'),
          if (done) Link('leaf', 'oxygen', label: 'oxygen', tone: 'good'),
        ],
        tokens: tokens,
      ),
    ],
    values: [
      Value('Inputs', done ? '3 of 3' : '${f.step + 1} of 3'),
      if (done) Value('Products', 'sugar, O2'),
    ],
  );
}