import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The Silk Road caravan',
  steps: ['Xi\'an', 'Dunhuang', 'Samarkand', 'Baghdad', 'Constantinople'],
  inputs: [Input('load', 'Extra packs', 0.6, min: 0, max: 1)],
  look: 'map',
);

Scene frame(Frame f) {
  final load = f.step == 0 ? 0.0 : f.number('load');
  final kg = (150 + 150 * load).round();
  final ids = ['xian', 'dun', 'sam', 'bag', 'con'];
  final names = ["Xi'an", 'Dunhuang', 'Samarkand', 'Baghdad', 'Constantinople'];
  final kinds = ['castle', 'house', 'stall', 'stall', 'castle'];
  final pos = [P(-7, -1.6), P(-4.2, 2.2), P(3.6, -2.2), P(6.4, 1.8), P(9, -1.2)];
  final goods = ['Silk leaves', 'Water and rest', 'Silk for spices', 'Spices and textiles', 'Silk sold west'];
  final spots = <List<Spot>>[
    [Spot('silk', label: 'Bolts of silk', tone: 'accent'), Spot('saddle', label: 'Pack saddle')],
    [Spot('hump', label: 'Fat for the desert', tone: 'accent'), Spot('waterskin', label: 'Water skin')],
    [Spot('spices', label: 'Spices', tone: 'accent'), Spot('silk', label: 'Silk to trade')],
    [Spot('spices', label: 'Spices', tone: 'accent'), Spot('rope', label: 'Lead rope')],
    [Spot('silk', label: 'Silk for Europe', tone: 'accent'), Spot('saddle', label: 'Pack saddle')],
  ][f.step];
  return Scene(
    caption: [
      "Caravans leave Xi'an loaded with bolts of silk, the most valued cargo on the route.",
      'Dunhuang is an oasis on the desert edge. Camels drink and rest here, and the hump fat fuels the next stage.',
      'In Samarkand, merchants trade silk for spices and other goods from the south and east.',
      'Baghdad is a great market city. Goods from India and Persia are bought and sold here, including spices and textiles.',
      'At Constantinople the silk is sold on to Europe, the western end of the route.',
    ][f.step],
    parts: [
      Diagram(
        things: [
          for (var i = 0; i < 5; i++)
            Prop(ids[i], kinds[i], label: names[i], at: pos[i], size: 1.1,
                tone: f.step == i ? 'accent' : 'muted'),
          Subject('c', 'laden-camel', at: P(0, 3.4), size: 3.4, tone: 'main',
              spots: spots, params: [Param('load', load)]),
        ],
        links: [
          for (var i = 0; i < 4; i++)
            Link(ids[i], ids[i + 1], style: 'dashed', bend: 0.15),
        ],
        tokens: [
          if (f.step > 0)
            Token('caravan', ids[f.step - 1], ids[f.step], label: 'silk', tone: 'good'),
        ],
      ),
    ],
    values: [Value('Load', kg, unit: 'kg'), Value('Goods', goods[f.step])],
  );
}