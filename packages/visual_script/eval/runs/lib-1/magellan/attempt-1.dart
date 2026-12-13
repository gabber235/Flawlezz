import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: "Magellan's voyage",
  steps: ['Atlantic', 'Strait', 'Pacific', 'Return home'],
  look: 'map',
);

Scene frame(Frame f) {
  final captions = [
    "The fleet leaves Spain and sails south-west across the Atlantic to Brazil.",
    "The ships pass through the strait at the tip of South America, a narrow and winding channel.",
    "The Pacific crossing takes about three months and the crew suffers from hunger. Magellan is killed in the Philippines in 1521.",
    "The Victoria sails west across the Indian Ocean and round the Cape of Good Hope, reaching Spain in 1522.",
  ];
  final legs = [
    ['west-europe', 'brazil'],
    ['brazil', 'andes'],
    ['andes', 'southeast-asia'],
    ['southeast-asia', 'southern-africa'],
    ['southern-africa', 'west-europe'],
  ];
  final labels = ['Atlantic', 'Strait', 'Pacific', 'Indian Ocean', 'Cape of Good Hope'];
  final active = [[0], [1], [2], [3, 4]][f.step];
  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(
        things: [
          Subject('map', 'world-map-continents', at: P(0, 0), size: 4, spots: [
            if (f.step == 0) Spot('atlantic', label: 'Atlantic', tone: 'accent'),
            if (f.step == 2) Spot('pacific', label: 'Pacific', tone: 'accent'),
          ]),
        ],
        links: [
          for (var i = 0; i < legs.length; i++)
            Link('map.${legs[i][0]}', 'map.${legs[i][1]}',
                label: active.contains(i) ? labels[i] : '',
                tone: active.contains(i) ? 'accent' : 'muted',
                bend: i == 2 ? 0.3 : 0),
        ],
        tokens: [
          for (final i in active)
            Token('ship$i', 'map.${legs[i][0]}', 'map.${legs[i][1]}', label: 'Fleet', tone: 'accent'),
        ],
      ),
    ],
    values: [Value('Ships', [5, 4, 3, 1][f.step])],
  );
}