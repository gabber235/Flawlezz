import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Photosynthesis in a leaf',
  steps: ['Sunlight', 'Water', 'Carbon dioxide', 'Sugar and oxygen'],
  look: 'sky',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'muted';
  final caption = [
    'Sunlight supplies the energy the leaf needs.',
    'Water comes up from the roots into the leaf.',
    'Carbon dioxide enters the leaf from the air.',
    'The leaf turns these into sugar and releases oxygen.',
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      Diagram(
        things: [
          Prop('leaf', 'leaf', label: 'Leaf', at: P(0, 0), size: 2.6, tone: 'main'),
          Prop('sun', 'sun', label: 'Sunlight', at: P(-2.6, -2), tone: hi(0)),
          Prop('water', 'drop', label: 'Water', at: P(-2.6, 2), tone: hi(1)),
          Prop('co2', 'cloud', label: 'Carbon dioxide', at: P(2.6, -2), tone: hi(2)),
          if (f.step >= 3) Node('sugar', 'Sugar', shape: 'round', at: P(2.6, 2), tone: 'good'),
          if (f.step >= 3) Node('oxy', 'Oxygen', shape: 'round', at: P(0, -3.2), tone: 'good'),
        ],
        links: [
          Link('sun', 'leaf', label: 'light', tone: hi(0)),
          Link('water', 'leaf', label: 'water', tone: hi(1)),
          Link('co2', 'leaf', label: 'CO2', tone: hi(2)),
          if (f.step >= 3) Link('leaf', 'sugar', label: 'sugar', tone: 'good'),
          if (f.step >= 3) Link('leaf', 'oxy', label: 'O2', tone: 'good'),
        ],
        tokens: [
          if (f.step == 0) Token('t_light', 'sun', 'leaf', label: 'light', tone: 'accent'),
          if (f.step == 1) Token('t_water', 'water', 'leaf', label: 'water', tone: 'accent'),
          if (f.step == 2) Token('t_co2', 'co2', 'leaf', label: 'CO2', tone: 'accent'),
        ],
      ),
    ],
    values: [Value('Made', f.step == 3 ? 'sugar and O2' : 'not yet')],
  );
}