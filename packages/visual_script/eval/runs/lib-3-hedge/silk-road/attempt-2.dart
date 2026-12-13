import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The Silk Road',
  steps: ["Xi'an", 'Dunhuang', 'Samarkand', 'Baghdad', 'Constantinople'],
  look: 'map',
);

Scene frame(Frame f) {
  final names = ['xian', 'dunhuang', 'samarkand', 'baghdad', 'constantinople'];
  final labels = ["Xi'an", 'Dunhuang', 'Samarkand', 'Baghdad', 'Constantinople'];
  final xs = [1.2, 0.7, -0.05, -0.75, -1.2];
  final ys = [0.1, -0.2, -0.15, 0.15, -0.25];
  final goods = ['Silk', 'Water and rest', 'Silk for horses', 'Spices and textiles', 'Silk, spices, glass'];
  final spots = ['silk', 'waterskin', 'spices', 'spices', 'silk'];
  final spotLabels = ['Silk', 'Water', 'Spices', 'Spices', 'Silk'];
  final captions = [
    "Caravans leave Xi'an loaded with silk, the goods that gave the road its name.",
    'Dunhuang sits at the edge of the desert. Caravans fill their water skins here before the long crossing.',
    'Samarkand is a market where merchants trade silk for horses, wool and spices.',
    'Baghdad receives goods from the Indian Ocean, including spices, and passes silk and textiles westward.',
    'Constantinople is the western end: silk, spices and glass reach Byzantine markets and Europe.',
  ];

  final things = <Thing>[
    Subject('w', 'world-map-continents', at: P(0, 0), size: 4, params: [Param('zones', 0.0)]),
  ];
  for (var i = 0; i < names.length; i++) {
    final tone = f.step == i ? 'accent' : (i < f.step ? 'good' : 'main');
    things.add(Node(names[i], labels[i], at: P(xs[i], ys[i]), tone: tone, shape: 'pill'));
  }
  things.add(Subject('c', 'laden-camel',
      at: P(xs[f.step], ys[f.step] + 0.45),
      size: 1.1,
      spots: [Spot(spots[f.step], label: spotLabels[f.step], tone: 'accent')]));

  final links = <Link>[];
  for (var i = 0; i < names.length - 1; i++) {
    links.add(Link(names[i], names[i + 1], style: 'dashed'));
  }

  final tokens = <Token>[];
  if (f.step < names.length - 1) {
    tokens.add(Token('t', names[f.step], names[f.step + 1], at: 0.5, label: 'Caravan', tone: 'accent'));
  }

  return Scene(
    caption: captions[f.step],
    parts: [Diagram(things: things, links: links, tokens: tokens)],
    values: [Value('Carrying', goods[f.step])],
  );
}