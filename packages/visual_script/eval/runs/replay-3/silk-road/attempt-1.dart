import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Silk Road: a caravan from east to west',
  steps: ["Xi'an", 'Dunhuang', 'Samarkand', 'Baghdad', 'Constantinople'],
  look: 'field',
);

Scene frame(Frame f) {
  final s = f.step;
  const names = ['xian', 'dunhuang', 'samarkand', 'baghdad', 'constantinople'];
  const labels = ["Xi'an", 'Dunhuang', 'Samarkand', 'Baghdad', 'Constantinople'];
  final spots = [P(7.9, 1.0), P(6.4, 0.7), P(3.8, 0.8), P(1.5, 1.4), P(0, 0.6)];
  const goods = ['Silk out', 'Jade, horses', 'Silver, glass', 'Spices, textiles', 'Silk, spices'];
  final captions = [
    "Caravans load silk at Xi'an, the start of the route. Silk goes west; jade and horses come east.",
    'At Dunhuang, the oasis where the northern and southern routes split, merchants restock water and trade jade.',
    'In Samarkand, Sogdian merchants trade silk for silver, glass, and wool from Persian and Central Asian markets.',
    'Baghdad, on the Tigris, takes in spices, ivory, and textiles from India and beyond.',
    'Constantinople ends the overland trade: silk and eastern spices reach the Mediterranean markets.',
  ];

  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: <Thing>[
          for (var i = 0; i < 5; i++)
            Prop(
              names[i],
              'pin',
              label: labels[i],
              at: spots[i],
              tone: i == s ? 'accent' : (i < s ? 'good' : 'main'),
            ),
        ],
        links: <Link>[
          for (var i = 0; i < 4; i++)
            Link(names[i], names[i + 1], style: 'dashed', tone: 'muted', bend: 0.1),
        ],
        tokens: <Token>[
          if (s < 4)
            Token('caravan', names[s], names[s + 1], label: 'silk', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Cities passed', s + 1),
      Value('Goods', goods[s]),
    ],
  );
}