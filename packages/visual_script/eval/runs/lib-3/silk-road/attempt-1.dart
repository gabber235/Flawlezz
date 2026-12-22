import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The Silk Road',
  steps: ["Xi'an", 'Dunhuang', 'Samarkand', 'Baghdad', 'Constantinople'],
  look: 'map',
);

Scene frame(Frame f) {
  final s = f.step;
  final cities = ["Xi'an", 'Dunhuang', 'Samarkand', 'Baghdad', 'Constantinople'];
  final captions = [
    "Caravans leave Xi'an loaded with silk, the good that gave the road its name.",
    'At Dunhuang the route splits, passing north or south of the Taklamakan desert.',
    'Samarkand was a market where Sogdian merchants traded goods from many lands.',
    'Baghdad was a major hub, passing silk and spices on toward the Mediterranean.',
    'Constantinople was the western end: silk and spices reached Europe from here.',
  ];

  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: [
          Subject(
            'w',
            'world-map-continents',
            at: P(0, 0),
            size: 4,
            spots: [
              if (s < 4)
                Spot('asia', label: cities[s], tone: 'accent')
              else
                Spot('europe', label: 'Constantinople', tone: 'accent'),
            ],
            params: [Param('zones', 0)],
          ),
        ],
        links: [
          Link('w.china', 'w.middle-east', label: 'Silk Road', bend: 0.3,
              tone: s <= 3 ? 'accent' : 'muted'),
          Link('w.middle-east', 'w.west-europe', label: 'to Constantinople',
              tone: s == 4 ? 'accent' : 'muted'),
        ],
        tokens: [
          if (s <= 3)
            Token('caravan', 'w.china', 'w.middle-east',
                at: [0.0, 0.33, 0.66, 1.0][s], label: 'silk', tone: 'accent')
          else
            Token('caravan', 'w.middle-east', 'w.west-europe',
                at: 1.0, label: 'silk', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Westbound', 'silk, spices'),
      Value('Eastbound', 'horses, silver'),
    ],
  );
}