import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: "Magellan's voyage, 1519 to 1522",
  steps: [
    'Sail from Seville',
    'Across the Atlantic',
    'Through the strait',
    'Across the Pacific',
    'The Philippines',
    'Home to Spain',
  ],
  look: 'map',
);

Scene frame(Frame f) {
  final s = f.step;
  const years = ['1519', '1519', '1520', '1520', '1521', '1522'];
  const ships = [5, 5, 3, 3, 2, 1];
  final legs = <List<String>>[
    ['spain', 'brazil'],
    ['brazil', 'strait'],
    ['strait', 'philippines'],
    ['philippines', 'cape'],
  ];
  final moving = {1: legs[0], 2: legs[1], 3: legs[2], 5: legs[3]}[s];

  return Scene(
    caption: [
      'Five ships leave Seville in 1519 and sail down the Atlantic.',
      'The fleet crosses to Brazil, then follows the coast south.',
      'The fleet enters the strait at the tip of South America, where one ship deserts.',
      'Beyond the strait the fleet crosses the Pacific, with little food and water.',
      'Magellan is killed at Mactan in 1521; the fleet is reduced and sails on.',
      'The Victoria, with a handful of survivors, crosses the Indian Ocean and reaches Spain in 1522.',
    ][s],
    parts: [
      Diagram(
        things: [
          Prop('spain', 'castle', label: 'Seville',
              at: P(0.5, 1.2), tone: s == 0 || s == 5 ? 'accent' : 'main'),
          Node('brazil', 'Brazil coast', at: P(3, 3.6), shape: 'pill',
              tone: s == 1 || s == 2 ? 'accent' : 'main'),
          Node('strait', 'Strait', at: P(2.2, 6.4), shape: 'pill',
              tone: s == 2 ? 'accent' : 'main'),
          Node('philippines', 'Philippines', at: P(8.2, 1.8), shape: 'pill',
              tone: s == 3 || s == 4 ? 'accent' : 'main'),
          Node('cape', 'Cape of Good Hope', at: P(4.8, 5.4), shape: 'pill',
              tone: s == 5 ? 'accent' : 'main'),
        ],
        links: [
          if (s >= 1) Link('spain', 'brazil', label: 'Atlantic',
              tone: s == 1 ? 'accent' : 'good'),
          if (s >= 2) Link('brazil', 'strait', label: 'South',
              tone: s == 2 ? 'accent' : 'good'),
          if (s >= 3) Link('strait', 'philippines', label: 'Pacific',
              tone: s == 3 ? 'accent' : 'good'),
          if (s >= 5) Link('philippines', 'cape', label: 'Indian Ocean',
              tone: 'accent'),
          if (s >= 5) Link('cape', 'spain', label: 'Home', tone: 'accent'),
        ],
        tokens: [
          if (moving != null)
            Token('ship', moving[0], moving[1], label: 'Victoria', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Year', years[s]),
      Value('Ships', ships[s]),
    ],
  );
}