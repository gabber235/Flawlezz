import 'package:visual/visual.dart';

const List<String> cityNames = [
  "Xi'an",
  'Dunhuang',
  'Samarkand',
  'Baghdad',
  'Constantinople',
];
const List<double> cityX = [136, 119, 86, 59, 40];
const List<double> cityY = [67, 36, 38, 72, 31];
const List<double> labelX = [136, 124, 80, 59, 40];
const List<double> labelY = [76, 26, 27, 80, 16];

const List<String> captions = [
  "Caravans at Xi'an load bales of silk, the goods that gave the route its name.",
  'Dunhuang is an oasis on the desert edge. Caravans refill water and supplies before the crossing.',
  'Sogdian merchants at Samarkand trade silk for horses, wool and other goods from Central Asia.',
  'At Baghdad, the route meets Indian and Persian trade. Spices, cotton and textiles change hands.',
  'Silk reaches Byzantine buyers. Gold coins and glassware are among the goods moving back east.',
];

const List<String> goodsNow = [
  'Silk bales',
  'Silk and water',
  'Horses and wool',
  'Spices and cotton',
  'Silk sold',
];

Visual visual() => Visual(
  title: 'The Silk Road',
  steps: ["Xi'an", 'Dunhuang', 'Samarkand', 'Baghdad', 'Constantinople'],
  inputs: <Input>[],
);

Scene frame(Frame f) {
  final s = f.step;
  final List<P> route = [
    for (var i = 0; i < 5; i++) P(cityX[i], cityY[i]),
  ];

  return Scene(
    caption: captions[s],
    parts: [
      Sketch([
        Poly('route', route, tone: 'muted'),
        if (s > 0) Poly('travelled', route.sublist(0, s + 1), tone: 'main'),
        for (var i = 0; i < 5; i++)
          Circle(
            'city$i',
            P(cityX[i], cityY[i]),
            1.8,
            tone: i <= s ? 'main' : 'muted',
          ),
        Circle('caravan', P(cityX[s], cityY[s]), 3.5, tone: 'accent'),
        for (var i = 0; i < 5; i++)
          Label(
            'name$i',
            P(labelX[i], labelY[i]),
            cityNames[i],
            tone: i == s ? 'accent' : 'muted',
          ),
      ]),
    ],
    values: [
      Value('Stop', s + 1),
      Value('Trade', goodsNow[s]),
    ],
  );
}