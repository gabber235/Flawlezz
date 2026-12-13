import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: "Magellan's voyage, 1519 to 1522",
  steps: [
    'Leave Spain',
    'Across the Atlantic',
    'The strait',
    'Across the Pacific',
    'The Philippines',
    'Return home',
  ],
  look: 'map',
);

Scene frame(Frame f) {
  final s = f.step;
  // Route legs in order: Spain-Brazil, Brazil-strait, strait-Philippines,
  // Philippines-Cape, Cape-Spain.
  final legs = [
    ['spain', 'brazil'],
    ['brazil', 'strait'],
    ['strait', 'philippines'],
    ['philippines', 'cape'],
    ['cape', 'spain'],
  ];
  // Index of the leg in progress for each step (-1 means none yet).
  final active = [-1, 0, 1, 2, 2, 4][s];
  final captions = [
    'Magellan sails from Seville with five ships in 1519.',
    'The fleet crosses the Atlantic and calls at Brazil.',
    'The ships pass through the strait at the tip of South America.',
    'The Pacific is crossed in over three months with little food.',
    'The fleet reaches the Philippines, where Magellan is killed in battle.',
    'Victoria rounds the Cape of Good Hope and returns to Spain in 1522.',
  ];

  String nodeTone(String id, List<int> steps) =>
      steps.contains(s) ? 'accent' : 'main';

  final links = <Link>[];
  for (var i = 0; i < legs.length; i++) {
    final tone = i < active ? 'good' : i == active ? 'accent' : 'muted';
    links.add(Link(legs[i][0], legs[i][1], style: 'line', tone: tone, bend: 0.15));
  }

  final tokens = <Token>[];
  if (active >= 0) {
    tokens.add(Token('ship', legs[active][0], legs[active][1],
        at: 0.5, label: 'Victoria', tone: 'accent'));
  }

  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: [
          Node('spain', 'Seville', shape: 'pill', at: P(0, 1), tone: nodeTone('spain', [0, 5])),
          Node('brazil', 'Brazil', shape: 'pill', at: P(3, 3), tone: nodeTone('brazil', [1])),
          Node('strait', 'Strait', sub: 'of Magellan', shape: 'pill', at: P(2, 6.5), tone: nodeTone('strait', [2])),
          Node('philippines', 'Philippines', shape: 'pill', at: P(8, 2.5), tone: nodeTone('philippines', [3, 4])),
          Node('cape', 'Cape of', sub: 'Good Hope', shape: 'pill', at: P(4.5, 7.5), tone: nodeTone('cape', [5])),
        ],
        links: links,
        tokens: tokens,
      ),
    ],
    values: [
      Value('Year', ['1519', '1520', '1520', '1520', '1521', '1522'][s]),
      Value('Ships', ['5', '5', '4', '3', '3', '1'][s]),
    ],
  );
}