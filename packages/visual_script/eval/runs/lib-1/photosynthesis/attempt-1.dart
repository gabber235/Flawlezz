import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Photosynthesis in a leaf',
  steps: ['Sunlight', 'Water', 'Carbon dioxide', 'Sugar and oxygen'],
  look: 'sky',
);

Scene frame(Frame f) {
  String tone(int i) => f.step == i ? 'accent' : f.step > i ? 'main' : 'muted';
  final captions = [
    'Sunlight supplies the energy that drives the reaction.',
    'Water is drawn up from the roots.',
    'Carbon dioxide enters the leaf from the air.',
    'The leaf makes sugar and releases oxygen.',
  ];
  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(things: [
        Prop('sun', 'sun', label: 'Sunlight', at: P(-10.5, 0), size: 1.4, tone: tone(0)),
        Node('plus1', '+', shape: 'round', at: P(-8.75, 0), tone: 'muted'),
        Prop('water', 'drop', label: 'Water', at: P(-7, 0), size: 1.4, tone: tone(1)),
        Node('plus2', '+', shape: 'round', at: P(-5.25, 0), tone: 'muted'),
        Prop('co2', 'cloud', label: 'Carbon dioxide', at: P(-3.5, 0), size: 1.4, tone: tone(2)),
        Prop('leaf', 'leaf', label: 'Chlorophyll', at: P(0, -1.6), size: 0.9, tone: 'muted'),
        Node('a0', '', shape: 'round', at: P(-1.6, 0), tone: 'muted'),
        Node('a1', '', shape: 'round', at: P(1.6, 0), tone: 'muted'),
        Prop('sugar', 'box', label: 'Sugar', at: P(3.5, 0), size: 1.4, tone: f.step == 3 ? 'good' : 'muted'),
        Node('plus3', '+', shape: 'round', at: P(5.25, 0), tone: 'muted'),
        Atom('o1', 'O', at: P(7, 0), tone: f.step == 3 ? 'good' : 'muted'),
        Atom('o2', 'O', at: P(8.4, 0), tone: f.step == 3 ? 'good' : 'muted'),
      ], links: [
        Link('a0', 'a1', style: 'arrow'),
        Link('o1', 'o2', style: 'double'),
      ]),
    ],
  );
}