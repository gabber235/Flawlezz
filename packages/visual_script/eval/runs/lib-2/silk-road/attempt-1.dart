import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The Silk Road caravan',
  steps: ["Xi'an", 'Dunhuang', 'Samarkand', 'Baghdad', 'Constantinople'],
  look: 'map',
);

Scene frame(Frame f) {
  final s = f.step;
  final names = ['xian', 'dunhuang', 'samarkand', 'baghdad', 'constantinople'];
  final labels = ["Xi'an", 'Dunhuang', 'Samarkand', 'Baghdad', 'Constantinople'];
  final goods = ['Silk leaves', 'Horses, jade', 'Silver, glass', 'Spices, paper', 'Silk, spices sold'];
  final spots = [P(0, 2), P(2, 1.4), P(4.4, 1), P(7, 2.4), P(9, 0.6)];
  final captions = [
    "Silk leaves Xi'an, the eastern capital, loaded on camels bound west.",
    'At Dunhuang the caravan rests at the oasis, trading for horses and jade and taking on water before the desert.',
    'In Samarkand, Sogdian merchants trade silk for silver and glass.',
    'Baghdad receives spices and paper, and sends goods on toward the Mediterranean.',
    'Constantinople buys silk and spices, and gold and glass travel back east.',
  ];

  String hi(int i) => s == i ? 'accent' : 'main';

  final things = <Thing>[
    Subject('camel', 'laden-camel', at: P(4.4, 4), size: 2.5,
        spots: [Spot('silk', label: 'Silk')],
        params: [Param('load', 0.2 + 0.2 * s)]),
    for (var i = 0; i < 5; i++)
      Node(names[i], labels[i], sub: goods[i], at: spots[i], tone: hi(i)),
  ];

  final links = <Link>[
    for (var i = 0; i < 4; i++)
      Link(names[i], names[i + 1], tone: i == s - 1 ? 'accent' : 'muted'),
  ];

  final tokens = <Token>[
    if (s >= 1) Token('caravan', names[s - 1], names[s], label: 'caravan', tone: 'accent'),
  ];

  return Scene(
    caption: captions[s],
    parts: [Diagram(things: things, links: links, tokens: tokens)],
    values: [
      Value('Stop', '${s + 1} of 5'),
      Value('Carrying', goods[s]),
    ],
  );
}