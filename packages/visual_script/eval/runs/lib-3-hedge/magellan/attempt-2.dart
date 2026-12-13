import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: "Magellan's voyage, 1519-1522",
  steps: [
    'Leave Spain',
    'Across the Atlantic',
    'The strait',
    'Across the Pacific',
    'The Philippines',
    'The Spice Islands',
    'Home to Spain',
  ],
  look: 'map',
);

Scene frame(Frame f) {
  final s = f.step;
  String hi(int i) => s == i ? 'accent' : 'main';

  final legs = [
    ['spain', 'brazil'],
    ['brazil', 'strait'],
    ['strait', 'guam'],
    ['guam', 'cebu'],
    ['cebu', 'tidore'],
    ['tidore', 'cape'],
    ['cape', 'spain'],
  ];
  final active = [-1, 0, 1, 2, 3, 4, 6][s];
  final ships = [5, 5, 4, 4, 3, 2, 1][s];
  final dates = ['Aug 1519', 'Dec 1519', 'Late 1520', 'Mar 1521', 'Apr 1521', 'Nov 1521', 'Sep 1522'][s];
  final captions = [
    'In August 1519 five ships left Seville under Ferdinand Magellan, with about 270 men.',
    'The fleet crossed the Atlantic and reached Rio de Janeiro in December 1519.',
    'The fleet passed the strait at the tip of South America in late 1520. It took about five weeks, and one ship turned back.',
    'The Pacific crossing took about three months with little fresh food. The fleet reached Guam in March 1521.',
    'Magellan was killed on Mactan in April 1521. The surviving crews sailed on from Cebu.',
    'The survivors reached the Spice Islands in November 1521 and loaded cloves.',
    'Only the Victoria, under Juan Sebastián Elcano, returned to Sanlúcar in September 1522, with 18 men.',
  ];

  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: [
          Blob('pacific', label: 'Pacific Ocean', at: P(6.2, 5.0), w: 6.4, h: 4.6, tone: 'muted'),
          Prop('spain', 'castle', label: 'Seville', at: P(0, 0), size: 1.4, tone: hi(0)),
          Prop('brazil', 'flag', label: 'Rio de Janeiro', at: P(2.4, 3.2), tone: hi(1)),
          Node('strait', 'Strait of Magellan', at: P(1.2, 7.0), shape: 'pill', tone: hi(2)),
          Node('guam', 'Guam', at: P(7.2, 2.4), shape: 'pill', tone: hi(3)),
          Prop('cebu', 'flag', label: 'Cebu', at: P(8.6, 3.8), tone: hi(4)),
          Node('tidore', 'Moluccas', at: P(10.2, 4.8), shape: 'pill', tone: hi(5)),
          Node('cape', 'Cape of Good Hope', at: P(3.4, 9.0), shape: 'pill', tone: hi(6)),
        ],
        links: [
          for (var i = 0; i < legs.length; i++)
            Link(legs[i][0], legs[i][1], tone: i == active ? 'accent' : 'muted', bend: i == 6 ? 0.3 : 0),
        ],
        tokens: [
          if (active >= 0)
            Token('fleet', legs[active][0], legs[active][1], label: 'Fleet'),
        ],
      ),
    ],
    values: [
      Value('Ships', ships),
      Value('Date', dates),
    ],
  );
}