import 'package:visual/visual.dart';

const names = ["Xi'an", 'Dunhuang', 'Samarkand', 'Baghdad', 'Constantinople'];
const kinds = ['stall', 'tree', 'stall', 'castle', 'castle'];
const xs = [6.0, 4.6, 3.3, 1.9, 0.0];
const ys = [1.6, 1.2, 1.5, 2.2, 1.4];
const trade = ['Silk', 'Jade, horses', 'Silk, spices', 'Paper, spices', 'Silk, glass, furs'];
const captions = [
  "Caravans leave Xi'an loaded with silk, the road's main export.",
  'Dunhuang, an oasis at the desert edge, trades jade and horses. Caravans restock water here.',
  'Sogdian merchants in Samarkand trade silk and spices westward.',
  "Baghdad's markets sell paper, textiles and spices. Papermaking spreads from here.",
  'Constantinople receives silk, glass and furs for markets in Europe.',
];

Visual visual() => Visual(
  title: 'The Silk Road',
  steps: ["Xi'an", 'Dunhuang', 'Samarkand', 'Baghdad', 'Constantinople'],
  look: 'map',
);

Scene frame(Frame f) {
  final s = f.step;
  final k = s < 4 ? s : 3;
  final ids = [for (var i = 0; i < 5; i++) 'c$i'];

  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: [
          for (var i = 0; i < 5; i++)
            Prop(
              ids[i],
              kinds[i],
              label: names[i],
              at: P(xs[i], ys[i]),
              tone: i == s ? 'accent' : (i < s ? 'good' : 'main'),
            ),
        ],
        links: [
          for (var i = 0; i < 4; i++)
            Link(ids[i], ids[i + 1], style: 'dashed', tone: 'muted'),
        ],
        tokens: [
          Token('caravan', ids[k], ids[k + 1], at: 0.5, label: 'caravan', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Stop', names[s]),
      Value('Trade', trade[s]),
    ],
  );
}