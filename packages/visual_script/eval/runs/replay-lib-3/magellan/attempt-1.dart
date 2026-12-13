import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: "Magellan's voyage, 1519–1522",
  steps: [
    'Leave Spain',
    'Across the Atlantic',
    'Through the strait',
    'Across the Pacific',
    'Reach the Philippines',
    'Return home',
  ],
  look: 'map',
);

Scene frame(Frame f) {
  final s = f.step;
  String hi(int i) => s == i ? 'accent' : 'main';
  String lit(bool on) => on ? 'accent' : 'muted';

  const captions = [
    'In 1519 five ships sailed from Spain under Ferdinand Magellan, a Portuguese captain in Spanish service.',
    'The fleet crossed the Atlantic and reached Brazil, where it restocked and repaired its ships.',
    'The strait at the tip of South America is a winding passage of rock, wind and cold. Two ships were already lost or deserted.',
    'Once through, the fleet crossed the Pacific in about three months, with little food and water and many crew sick.',
    'In 1521 Magellan was killed in the Philippines. The survivors kept sailing with fewer ships and men.',
    'Only one ship, the Victoria under Juan Sebastián Elcano, sailed the Indian Ocean and the Cape of Good Hope back to Spain in 1522.',
  ];
  const ships = [5, 5, 3, 3, 2, 1];
  const years = ['1519', '1519', '1520', '1520–21', '1521', '1522'];

  // The fleet's position on the current leg: link from, link to, fraction along it.
  final leg = <(String, String, double)>[
    ('spain', 'brazil', 0.1),
    ('brazil', 'strait', 0.5),
    ('strait', 'pacific', 0.5),
    ('pacific', 'phil', 0.5),
    ('pacific', 'phil', 0.95),
    ('cape', 'spain', 0.5),
  ][s];

  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: [
          Prop('spain', 'castle', label: 'Spain', at: P(0, 2), size: 1.6, tone: hi(0)),
          Node('brazil', 'Brazil', at: P(3, 4), tone: hi(1)),
          Node('strait', 'Strait of Magellan', at: P(3, 8), tone: hi(2)),
          Node('pacific', 'Pacific Ocean', at: P(7, 6), tone: hi(3)),
          Prop('phil', 'flag', label: 'Philippines', at: P(10, 3), size: 1.6, tone: hi(4)),
          Node('cape', 'Cape of Good Hope', at: P(5, 11), tone: hi(5)),
        ],
        links: [
          Link('spain', 'brazil', label: 'Atlantic', bend: 0.2, tone: lit(s == 0 || s == 1)),
          Link('brazil', 'strait', label: 'South Atlantic', tone: lit(s == 1 || s == 2)),
          Link('strait', 'pacific', label: 'Strait', bend: -0.2, tone: lit(s == 2 || s == 3)),
          Link('pacific', 'phil', label: 'Pacific', tone: lit(s == 3 || s == 4)),
          Link('phil', 'cape', label: 'Indian Ocean', bend: 0.2, tone: lit(s == 5)),
          Link('cape', 'spain', label: 'Home', bend: 0.2, tone: lit(s == 5)),
        ],
        tokens: [
          Token('fleet', leg.$1, leg.$2, at: leg.$3, label: 'Fleet', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Ships', ships[s]),
      Value('Year', years[s]),
    ],
  );
}