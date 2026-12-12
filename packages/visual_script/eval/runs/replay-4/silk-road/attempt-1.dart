import 'package:visual/visual.dart';

final cities = ["Xi'an", 'Dunhuang', 'Samarkand', 'Baghdad', 'Constantinople'];
final ids = ['xian', 'dun', 'sam', 'bag', 'con'];
final spots = <P>[P(7.9, 4.0), P(6.5, 1.0), P(3.8, 1.2), P(1.5, 4.4), P(0, 0.5)];
final legTrade = ['silk, horses', 'silk, wool', 'silk, spices', 'silk, paper'];
final captions = [
  "Silk leaves Xi'an, the eastern start of the caravan route.",
  'At the oasis gate, caravans rest. Silk moves west; horses and wool come east.',
  'Sogdian merchants broker much of the trade. Silk and spices move west.',
  'Baghdad is a hub for silk, spices, and papermaking that spread west from China.',
  'The route ends here. Silk is sold on into Europe, and gold coins flow east.',
];

Visual visual() => Visual(
  title: 'The Silk Road: east to west',
  steps: cities,
  look: 'field',
);

Scene frame(Frame f) {
  final i = f.step;
  String tone(int k) => k == i ? 'accent' : (k < i ? 'good' : 'muted');

  return Scene(
    caption: captions[i],
    parts: [
      Diagram(
        things: [
          for (var k = 0; k < 5; k++)
            Prop(ids[k], 'pin', label: cities[k], at: spots[k], tone: tone(k)),
        ],
        links: [
          for (var k = 0; k < 4; k++)
            Link(ids[k], ids[k + 1], label: legTrade[k], style: 'dashed'),
        ],
        tokens: [
          if (i > 0)
            Token('caravan', ids[i - 1], ids[i], label: 'silk', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Stop', cities[i]),
      Value('Stops passed', i + 1),
    ],
  );
}