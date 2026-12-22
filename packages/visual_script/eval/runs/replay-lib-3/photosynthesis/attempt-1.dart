import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Photosynthesis in a leaf',
  steps: ['Sunlight in', 'Water in', 'Carbon dioxide in', 'Sugar and oxygen out'],
  look: 'sky',
);

Scene frame(Frame f) {
  final s = f.step;
  return Scene(
    caption: [
      'Sunlight falls on the leaf and supplies the energy.',
      'Water comes up from the roots into the leaf.',
      'Carbon dioxide enters from the air through the leaf.',
      'The leaf makes sugar and releases oxygen.',
    ][s],
    parts: [
      Diagram(
        things: <Thing>[
          Prop('leaf', 'leaf', label: 'Leaf', at: P(0, 0), size: 2.6, tone: s == 3 ? 'accent' : 'main'),
          if (s >= 0) Prop('sun', 'sun', label: 'Sunlight', at: P(-5, -1.6), size: 1.1, tone: s == 0 ? 'accent' : 'main'),
          if (s >= 1) Prop('water', 'drop', label: 'Water', at: P(-5, 0), size: 1, tone: s == 1 ? 'accent' : 'main'),
          if (s >= 2) Prop('co2', 'cloud', label: 'Carbon dioxide', at: P(-5, 1.6), size: 1.1, tone: s == 2 ? 'accent' : 'main'),
          if (s >= 3) Node('sugar', 'Sugar', sub: 'C6H12O6', shape: 'round', at: P(5, -0.8), tone: 'good'),
          if (s >= 3) Atom('o1', 'O', at: P(5, 1.2)),
          if (s >= 3) Atom('o2', 'O', at: P(6, 1.2)),
        ],
        links: <Link>[
          if (s >= 3) Link('leaf', 'sugar', style: 'arrow'),
          if (s >= 3) Link('leaf', 'o1', style: 'arrow'),
          if (s >= 3) Link('o1', 'o2', style: 'double'),
        ],
      ),
    ],
    values: [
      Value('Inputs in', [1, 2, 3, 3][s]),
      Value('Outputs', s == 3 ? 2 : 0),
    ],
  );
}