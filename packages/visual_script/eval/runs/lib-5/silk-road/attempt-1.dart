import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Caravan route of the Silk Road',
  steps: ["Leaving Xi'an", 'Oasis at Dunhuang', 'Market at Samarkand', 'Crossing to Baghdad', 'Arriving at Constantinople'],
  look: 'map',
);

Scene frame(Frame f) {
  final names = ["Xi'an", 'Dunhuang', 'Samarkand', 'Baghdad', 'Constantinople'];
  final kinds = ['castle', 'house', 'stall', 'house', 'castle'];
  final pos = [P(-6, -1), P(-3.6, -0.4), P(-1.2, -1), P(1.4, -0.4), P(4, -1)];
  final caption = [
    "In Xi'an, bolts of silk are tied to a pack saddle. Silk was light and precious, worth carrying for months.",
    'At Dunhuang the caravan refills its water skins at the oasis and trades for fresh horses.',
    'In Samarkand silk is traded for spices, and the caravan gains more packs for the desert crossing.',
    'Spices, paper and glass move west from Baghdad, where the caravans gather before the last stretch.',
    'Silk and glass reach Constantinople, where European merchants buy them and gold moves east.',
  ][f.step];
  return Scene(
    caption: caption,
    parts: [
      Diagram(
        things: [
          for (var i = 0; i < 5; i++)
            Prop('c$i', kinds[i], label: names[i], at: pos[i], size: 1.1,
                tone: i == f.step ? 'accent' : i < f.step ? 'main' : 'muted'),
          Subject('camel', 'laden-camel', at: P(-2, 2.4), size: 2.6, tone: 'main',
              spots: [Spot('silk', label: 'Silk', tone: 'accent')],
              params: [Param('load', 0.6)]),
        ],
        links: [for (var i = 0; i < 4; i++) Link('c$i', 'c${i + 1}', style: 'dashed', bend: 0.1)],
        tokens: [if (f.step > 0) Token('caravan', 'c${f.step - 1}', 'c${f.step}', label: 'silk', tone: 'good')],
      ),
    ],
    values: [
      Value('City', names[f.step]),
      Value('Stage', '${f.step + 1} of 5'),
    ],
  );
}