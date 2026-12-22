import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: "Magellan's voyage, 1519 to 1522",
  steps: ['Leave Spain', 'Through the strait', 'Across the Pacific', 'Reach the Philippines', 'Return home'],
  look: 'map',
);

Scene frame(Frame f) {
  final segs = [
    ['w.west-europe', 'w.brazil', 'Atlantic'],
    ['w.brazil', 'w.andes', 'Strait'],
    ['w.andes', 'w.southeast-asia', 'Pacific'],
    ['w.southeast-asia', 'w.southern-africa', 'Indian'],
    ['w.southern-africa', 'w.west-europe', 'Home'],
  ];
  const current = [0, 1, 2, 2, 4][f.step];

  return Scene(
    caption: [
      'In 1519 Magellan sailed from Spain and crossed the Atlantic toward South America.',
      'His fleet entered the strait at the southern tip of South America, a narrow and dangerous passage.',
      'Beyond the strait the ships crossed the Pacific, which was far wider than expected.',
      'After months at sea the fleet reached the Philippines, where Magellan died in 1521.',
      'In 1522 the Victoria, the last ship, completed the route west around Africa and returned to Spain.',
    ][f.step],
    parts: [
      Diagram(
        things: [
          Subject('w', 'world-map-continents', at: P(0, 0), size: 4, spots: [Spot('pacific', label: 'Pacific')], params: [Param('zones', 0)]),
        ],
        links: [
          for (var i = 0; i < segs.length; i++)
            Link(
              segs[i][0],
              segs[i][1],
              label: i == current ? segs[i][2] : '',
              tone: i < current ? 'good' : i == current ? 'accent' : 'muted',
            ),
        ],
        tokens: [
          Token('ship', segs[current][0], segs[current][1], at: 0.5, label: 'Ship', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Ships sailed', 5),
      Value('Ships returned', f.step == 4 ? 1 : 0),
    ],
  );
}