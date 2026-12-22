import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The Silk Road',
  steps: ["Xi'an", 'Dunhuang', 'Samarkand', 'Baghdad', 'Constantinople'],
  look: 'map',
);

Scene frame(Frame f) {
  final ids = ['xian', 'dunhuang', 'samarkand', 'baghdad', 'constantinople'];
  final names = ["Xi'an", 'Dunhuang', 'Samarkand', 'Baghdad', 'Constantinople'];
  final places = [P(1.6, -0.3), P(0.9, -0.6), P(0.2, -0.4), P(-0.7, 0.2), P(-1.5, -0.4)];
  final goods = [
    'Silk is bought and loaded onto camels.',
    'Oasis wells refill the water; jade and horses change hands.',
    'Merchants trade silk for spices, glass and dyes.',
    'Spices from India and Arabia are sold on to the west.',
    'Silk and spices reach Europe, where they sell for high prices.',
  ];
  final stock = ['Silk', 'Jade', 'Spices', 'Spices, ivory', 'Silk, spices'];

  return Scene(
    caption: goods[f.step],
    parts: [
      Diagram(
        things: [
          Subject('w', 'world-map-continents', at: P(0.4, 1.8), size: 3,
              spots: [Spot('asia', label: 'Asia'), Spot('europe', label: 'Europe')],
              params: [Param('zones', 0)]),
          for (var i = 0; i < ids.length; i++)
            Node(ids[i], names[i], at: places[i], shape: 'pill',
                tone: f.step == i ? 'accent' : 'main'),
        ],
        links: [
          Link('w.china', 'xian', style: 'line', tone: 'muted'),
          for (var i = 0; i < ids.length - 1; i++)
            Link(ids[i], ids[i + 1], style: 'dashed', bend: 0.2),
        ],
        tokens: [
          if (f.step > 0)
            Token('caravan', ids[f.step - 1], ids[f.step], at: 0.5, label: 'caravan', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Stop', names[f.step]),
      Value('Goods', stock[f.step]),
    ],
  );
}