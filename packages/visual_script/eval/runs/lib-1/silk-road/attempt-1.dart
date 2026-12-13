import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The Silk Road',
  steps: ["Xi'an", 'Dunhuang', 'Samarkand', 'Baghdad', 'Constantinople'],
  look: 'map',
);

Scene frame(Frame f) {
  const names = ['xian', 'dun', 'sam', 'bag', 'con'];
  const labels = ["Xi'an", 'Dunhuang', 'Samarkand', 'Baghdad', 'Constantinople'];
  final cities = [P(0, 2), P(2.4, 1.2), P(4.8, 2), P(7.2, 1.2), P(9.6, 2)];
  final camelAt = [P(0, 0.6), P(2.4, -0.2), P(4.8, 0.6), P(7.2, -0.2), P(9.6, 0.6)];
  final goods = ['Silk leaves the capital', 'Water and jade are traded', 'Silk is traded for silver', 'Spices and ivory arrive', 'Eastern goods reach Europe'];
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
  things.add(Subject('camel', 'laden-camel', at: camelAt[s], size: 2.5, tone: 'accent', params: [Param('load', 0.6)]));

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