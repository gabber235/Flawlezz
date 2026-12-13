import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The Silk Road caravan',
  steps: ["Xi'an", 'Dunhuang', 'Samarkand', 'Baghdad', 'Constantinople'],
  inputs: [],
);

final cityNames = ["Xi'an", 'Dunhuang', 'Samarkand', 'Baghdad', 'Constantinople'];
final cityPts = [P(148, 70), P(122, 56), P(76, 40), P(44, 58), P(14, 38)];
final namePts = [P(148, 60), P(122, 44), P(76, 30), P(44, 68), P(34, 28)];
final kmFromXian = [0, 1300, 3700, 6200, 8100];
final goods = [
  'Silk, lacquer',
  'Silk, horses, jade',
  'Silver, wool, glass',
  'Spices, ceramics, paper',
  'Silk, spices, glass',
];
final captions = [
  "Xi'an, the eastern start. Caravans loaded Chinese silk and lacquerware for the long journey west.",
  'Dunhuang sat at the edge of the desert. Silk was traded here for horses and jade, and supplies were restocked.',
  'In Samarkand, Sogdian merchants traded Chinese silk for silver, wool and glassware.',
  'Baghdad, capital of the Abbasid caliphate, received spices and Chinese ceramics. It also produced paper.',
  'Constantinople, the western end, bought silk and spices and sold glassware. Few merchants made the whole trip.',
];

Scene frame(Frame f) {
  final s = f.step;
  return Scene(
    caption: captions[s],
    parts: [
      Sketch([
        Seg('dir', P(146, 12), P(14, 12), tone: 'muted', arrow: true),
        Label('dirText', P(80, 4), 'Caravan route: east to west', tone: 'muted'),
        for (var i = 0; i < 4; i++)
          Seg(
            'leg$i',
            cityPts[i],
            cityPts[i + 1],
            tone: i < s ? 'accent' : 'muted',
            dashed: i >= s,
          ),
        for (var i = 0; i < 5; i++)
          if (i == s)
            Circle('caravan', cityPts[i], 4.5, tone: 'accent')
          else
            Circle('city$i', cityPts[i], 2.2, tone: 'main'),
        for (var i = 0; i < 5; i++)
          Label(
            'name$i',
            namePts[i],
            cityNames[i],
            tone: i == s ? 'accent' : 'main',
          ),
        Label('goods', P(80, 90), goods[s], tone: 'accent'),
      ]),
    ],
    values: [
      Value('Stop', s + 1),
      Value("Approx. km from Xi'an", kmFromXian[s], unit: 'km'),
    ],
  );
}