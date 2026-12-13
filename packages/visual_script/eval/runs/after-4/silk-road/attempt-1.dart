import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The Silk Road caravan route',
  steps: ['Xi\'an', 'Dunhuang', 'Samarkand', 'Baghdad', 'Constantinople'],
  look: 'field',
);

Scene frame(Frame f) {
  const ids = ['x', 'd', 's', 'b', 'c'];
  const cities = ['Xi\'an', 'Dunhuang', 'Samarkand', 'Baghdad', 'Constantinople'];
  final pos = [P(0, 1), P(1.4, 0.6), P(2.8, 0.7), P(4, 1.4), P(5.2, 0.9)];
  const trades = ['Silk', 'Silk, jade', 'Silk for silver', 'Spices, paper', 'Furs, glass'];
  const captions = [
    'The caravan leaves Xi\'an, the eastern start of the road, carrying silk.',
    'At Dunhuang, an oasis town, traders exchange silk for jade and fresh supplies.',
    'In Samarkand, Sogdian merchants trade silk for silver and glassware.',
    'Baghdad receives spices and paper from the east and sends glass and ceramics on.',
    'Constantinople, at the western end, buys silk and spices and sells furs and glass.',
  ];

  final things = <Thing>[];
  for (var i = 0; i < 5; i++) {
    final tone = i == f.step ? 'accent' : (i < f.step ? 'good' : 'muted');
    things.add(Prop(ids[i], 'pin', label: cities[i], at: pos[i], tone: tone));
  }

  final links = <Link>[
    for (var i = 0; i < 4; i++) Link(ids[i], ids[i + 1], style: 'line'),
  ];

  final tokens = <Token>[
    if (f.step > 0)
      Token('caravan', ids[f.step - 1], ids[f.step], label: 'Caravan', tone: 'accent'),
  ];

  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(things: things, links: links, tokens: tokens),
    ],
    values: [
      Value('Stop', '${f.step + 1} of 5'),
      Value('Traded', trades[f.step]),
    ],
  );
}