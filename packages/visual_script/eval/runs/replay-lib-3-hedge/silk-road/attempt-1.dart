import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The Silk Road',
  steps: ["Xi'an", 'Dunhuang', 'Samarkand', 'Baghdad', 'Constantinople'],
  look: 'map',
);

Scene frame(Frame f) {
  final s = f.step;
  final captions = [
    "Caravans leave Xi'an, the Chinese capital, loaded with bolts of silk.",
    'Dunhuang, an oasis on the desert edge, was the last stop for water before the dry basins.',
    'At Samarkand, Sogdian merchants bought silk and sold it on to buyers further west.',
    'Baghdad received spices and ivory that had come overland and by sea from India.',
    'Constantinople was the western end of the route, where silk and spices reached Europe.',
  ];
  final goods = ['Silk', 'Silk, jade', 'Silk, textiles', 'Spices, ivory', 'Silk, spices'];
  final stops = ['Xi\'an', 'Dunhuang', 'Samarkand', 'Baghdad', 'Constantinople'];

  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: [
          Subject('w', 'world-map-continents', at: P(0, 0), size: 4,
              spots: [Spot(s == 4 ? 'europe' : 'asia', label: stops[s], tone: 'accent')]),
          Subject('c', 'laden-camel', at: P(-3, 1.5), size: 1.4,
              params: [Param('load', 0.6)], tone: 'accent'),
        ],
        links: [
          Link('w.china', 'w.middle-east', label: 'Silk Road', tone: 'accent'),
          Link('w.middle-east', 'w.west-europe', label: 'to Europe'),
        ],
        tokens: [
          if (s < 4) Token('caravan', 'w.china', 'w.middle-east', label: 'silk', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Stop', stops[s]),
      Value('Goods', goods[s]),
    ],
  );
}