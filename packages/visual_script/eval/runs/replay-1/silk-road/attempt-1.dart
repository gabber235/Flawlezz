import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The Silk Road caravan route',
  steps: ["Xi'an", 'Dunhuang', 'Samarkand', 'Baghdad', 'Constantinople'],
  look: 'field',
);

Scene frame(Frame f) {
  final s = f.step;
  final names = ["Xi'an", 'Dunhuang', 'Samarkand', 'Baghdad', 'Constantinople'];
  final ids = ['xian', 'dun', 'sam', 'bag', 'con'];
  final spots = [P(0, 1.2), P(2, 1.6), P(4.4, 1.0), P(6.8, 2.0), P(9, 1.0)];
  final goods = ['Silk, lacquer', 'Jade, horses', 'Silk, paper', 'Spices, textiles', 'Spices, glass'];
  final captions = [
    "Xi'an: the caravan sets out loaded with silk and lacquer for the west.",
    "Dunhuang: an oasis at the edge of the desert. Jade and horses are traded here.",
    'Samarkand: Sogdian merchants trade silk and paper, which spread westward from China.',
    'Baghdad: the Abbasid capital. Spices and textiles arrive by land and sea from the east.',
    'Constantinople: the western end of the route. Spices and glass sell to Byzantine and European buyers.',
  ];

  String toneOf(int i) => i == s ? 'accent' : (i < s ? 'good' : 'muted');

  final k = s < 4 ? s : 3;
  final progress = s < 4 ? 0.5 : 1.0;

  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: [
          for (var i = 0; i < 5; i++)
            Node(
              ids[i],
              names[i],
              sub: goods[i],
              shape: 'pill',
              at: spots[i],
              tone: toneOf(i),
            ),
        ],
        links: [
          for (var i = 0; i < 4; i++)
            Link(ids[i], ids[i + 1], bend: 0.2, tone: 'muted'),
        ],
        tokens: [
          Token('caravan', ids[k], ids[k + 1], at: progress, label: 'camel', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Stops', s + 1),
      Value('Goods', goods[s]),
    ],
  );
}