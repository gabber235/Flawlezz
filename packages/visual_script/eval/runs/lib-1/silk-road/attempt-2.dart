import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The Silk Road',
  steps: ["Xi'an", 'Dunhuang', 'Samarkand', 'Baghdad', 'Constantinople'],
  look: 'map',
);

Scene frame(Frame f) {
  const names = ['xian', 'dun', 'sam', 'bag', 'con'];
  const labels = ["Xi'an", 'Dunhuang', 'Samarkand', 'Baghdad', 'Constantinople'];
  final cities = [P(0, 2), P(3, 1), P(6, 2), P(9, 1), P(12, 2)];
  final goods = [
    'Silk leaves the capital',
    'Jade and water traded',
    'Silk traded for silver',
    'Spices and ivory arrive',
    'Goods reach Europe',
  ];
  final captions = [
    "Caravans leave Xi'an loaded with silk bound for the west.",
    'At Dunhuang, travellers rest and restock before crossing the desert. Jade and horses change hands here.',
    'At Samarkand, Sogdian merchants trade silk for silver, wool and horses.',
    'At Baghdad, goods from India and Persia meet. Spices and ivory are sold in the markets.',
    'Silk, spices and gems reach Constantinople, and goods pass on to Europe.',
  ];
  final s = f.step;

  final things = <Thing>[];
  for (var i = 0; i < 5; i++) {
    things.add(Prop(names[i], 'castle', label: labels[i], at: cities[i], tone: i == s ? 'accent' : 'main'));
  }

  final links = <Link>[];
  for (var i = 0; i < 4; i++) {
    links.add(Link(names[i], names[i + 1], style: 'dashed'));
  }

  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: things,
        links: links,
        tokens: [if (s < 4) Token('silk', names[s], names[s + 1], label: 'silk', tone: 'accent')],
      ),
    ],
    values: [
      Value('Route', 'East to west'),
      Value('Goods', goods[s]),
    ],
  );
}