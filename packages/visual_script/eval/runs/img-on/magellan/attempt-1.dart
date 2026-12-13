import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: "Magellan's voyage, 1519 to 1522",
  steps: [
    'Leave Spain, 1519',
    'Down the coast, 1519',
    'Through the strait, 1520',
    'Reach the Philippines, 1521',
    'Magellan is killed, 1521',
    'Round the Cape, 1522',
    'Home at Seville, 1522',
  ],
  look: 'map',
);

Scene frame(Frame f) {
  final i = f.step;
  final legs = [
    ['seville', 'brazil'],
    ['brazil', 'strait'],
    ['strait', 'guam'],
    ['guam', 'ph'],
    ['ph', 'cape'],
    ['cape', 'seville'],
  ];
  final leg = i < 5 ? i : 5;
  String hi(int s) => i == s ? 'accent' : 'main';

  final links = <Link>[
    for (var k = 0; k < legs.length; k++)
      Link(legs[k][0], legs[k][1],
          style: 'dashed',
          tone: k == leg ? 'accent' : 'muted',
          bend: k == 2 ? 0.2 : 0),
  ];

  final things = <Thing>[
    Blob('sa', label: 'South America', at: P(2.8, 5.5), w: 2.4, h: 5, tone: 'muted'),
    Prop('seville', 'castle', label: 'Seville', at: P(0, 1.5),
        tone: i == 0 || i == 6 ? 'accent' : 'main'),
    Prop('brazil', 'flag', label: 'Brazil', at: P(3.4, 3.5), tone: hi(1)),
    Prop('strait', 'flag', label: 'Strait', at: P(2.6, 7.4), tone: hi(2)),
    Prop('guam', 'flag', label: 'Guam', at: P(9.5, 2.5), tone: hi(3)),
    Prop('ph', 'flag', label: 'Philippines', at: P(11, 1.5),
        tone: i == 3 || i == 4 ? 'accent' : 'main'),
    Prop('cape', 'flag', label: 'Cape of Good Hope', at: P(0.6, 6.8), tone: hi(5)),
  ];

  final captions = [
    'Five ships leave Seville in 1519 and sail southwest across the Atlantic toward South America.',
    'The fleet follows the South American coast south, searching for a passage to the west.',
    'After the strait, the fleet crosses the Pacific in about 99 days, with little fresh food.',
    'The fleet reaches Guam and then the Philippines, where Magellan takes part in local conflicts.',
    'Magellan is killed at Mactan in April 1521; the fleet is weakened and sails on under Elcano.',
    'Only Victoria is left, under Elcano. It rounds the Cape of Good Hope and sails north up the Atlantic.',
    'Victoria reaches Seville in September 1522 with 18 men: the first ship to sail around the world.',
  ];

  return Scene(
    caption: captions[i],
    parts: [
      Diagram(
        things: things,
        links: links,
        tokens: [
          Token('fleet', legs[leg][0], legs[leg][1], at: 0.5,
              label: 'fleet', tone: 'accent'),
        ],
      ),
    ],
    values: [Value('Ships', [5, 5, 3, 3, 2, 1, 1][i])],
  );
}