import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: "Magellan's voyage, 1519 to 1522",
  steps: ['From Spain', 'Across the Atlantic', 'Through the strait', 'Across the Pacific', 'Home'],
  look: 'map',
);

Scene frame(Frame f) {
  final s = f.step;
  final legs = [
    ['spain', 'brazil'],
    ['brazil', 'strait'],
    ['strait', 'pac'],
    ['pac', 'phil'],
    ['cape', 'spain'],
  ];
  final leg = legs[s];
  String hi(String id) => (id == leg[0] || id == leg[1]) ? 'accent' : 'main';
  final captions = [
    'The fleet of five ships leaves Seville in 1519, heading southwest.',
    'The ships cross the Atlantic and reach the coast of Brazil, then head south.',
    'The strait at the tip of South America is narrow and winding; it takes weeks to pass.',
    'The fleet enters a calm ocean and crosses the Pacific to the Philippines.',
    'One ship, the Victoria, rounds the Cape of Good Hope and returns to Spain in 1522.',
  ];
  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: [
          Prop('globe', 'globe', at: P(4.5, 4.5), size: 3, tone: 'muted'),
          Node('spain', 'Seville', at: P(0, 1), tone: hi('spain')),
          Node('brazil', 'Brazil', at: P(3, 3.5), tone: hi('brazil')),
          Node('strait', 'Strait', at: P(2.5, 7), tone: hi('strait')),
          Node('pac', 'Pacific', at: P(7, 4), tone: hi('pac')),
          Node('phil', 'Philippines', at: P(9, 1.5), tone: hi('phil')),
          Node('cape', 'Cape Good Hope', at: P(5, 9), tone: hi('cape')),
          Prop('ship', 'ship', label: 'Victoria', at: P(4, 6), size: 0.9, tone: 'good'),
        ],
        links: [
          for (var i = 0; i < legs.length; i++)
            Link(legs[i][0], legs[i][1], tone: i == s ? 'accent' : 'muted', bend: 0.15),
        ],
        tokens: [Token('ship', leg[0], leg[1], label: 'Fleet', tone: 'accent')],
      ),
    ],
    values: [
      Value('Year', ['1519', '1520', '1521', '1522', '1522'][s]),
      Value('Ships', ['5', '4', '3', '2', '1'][s]),
    ],
  );
}