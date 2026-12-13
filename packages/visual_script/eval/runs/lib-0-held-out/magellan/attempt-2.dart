import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: "Magellan's voyage, 1519–1522",
  steps: ['Across the Atlantic', 'Through the strait', 'Across the Pacific', 'Return home'],
  look: 'map',
);

Scene frame(Frame f) {
  final legs = [
    ['spain', 'rio', 'Atlantic'],
    ['rio', 'strait', 'South America'],
    ['strait', 'guam', 'Pacific'],
    ['guam', 'cebu', 'Philippines'],
    ['cebu', 'cape', 'Indian Ocean'],
    ['cape', 'spain', 'Home'],
  ];
  final active = [
    [0],
    [1],
    [2, 3],
    [4, 5],
  ][f.step];
  bool hot(String id) => active.any((i) => legs[i].contains(id));
  String tone(String id) => hot(id) ? 'accent' : 'main';

  return Scene(
    caption: [
      'Magellan leaves Spain in 1519 and sails south-west across the Atlantic to Brazil.',
      'The fleet sails south along South America and enters the strait at its tip.',
      'The Pacific crossing takes months; the fleet reaches Guam, then the Philippines.',
      'Magellan dies in the Philippines. Elcano sails the Victoria home by the Indian Ocean and the Cape of Good Hope.',
    ][f.step],
    parts: [
      Diagram(
        things: [
          Node('spain', 'Spain', at: P(0, 0), tone: tone('spain')),
          Node('rio', 'Rio de Janeiro', at: P(5, 4), tone: tone('rio')),
          Node('strait', 'Strait of Magellan', at: P(1, 10), tone: tone('strait')),
          Node('guam', 'Guam', at: P(12, 3), tone: tone('guam')),
          Node('cebu', 'Philippines', at: P(12, 7), tone: tone('cebu')),
          Node('cape', 'Cape of Good Hope', at: P(9, 12), tone: tone('cape')),
        ],
        links: [
          for (var i = 0; i < legs.length; i++)
            Link(
              legs[i][0],
              legs[i][1],
              label: legs[i][2],
              tone: active.contains(i) ? 'accent' : 'muted',
            ),
        ],
        tokens: [
          for (final i in active)
            Token('ship$i', legs[i][0], legs[i][1], label: 'Ship', tone: 'accent'),
        ],
      ),
    ],
    values: [Value('Year', [1519, 1520, 1521, 1522][f.step])],
  );
}