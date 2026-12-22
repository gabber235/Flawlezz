import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The Silk Road',
  steps: ["Xi'an", 'Dunhuang', 'Samarkand', 'Baghdad', 'Constantinople'],
  look: 'map',
);

final ids = ['xian', 'dunhuang', 'samarkand', 'baghdad', 'constantinople'];
final names = ["Xi'an", 'Dunhuang', 'Samarkand', 'Baghdad', 'Constantinople'];
final places = [P(8, 2.5), P(6.4, 2.2), P(4.6, 2.8), P(2.6, 3.2), P(0.5, 2)];

Scene frame(Frame f) {
  String tone(int i) => f.step == i
      ? 'accent'
      : f.step > i
          ? 'good'
          : 'muted';

  return Scene(
    caption: [
      "Xi'an, the eastern start. Caravans left loaded with silk, which was sold west.",
      'Dunhuang, an oasis on the desert edge. Caravans rested here and restocked water before the long crossing west.',
      'Samarkand, in Sogdiana. Sogdian merchants traded Chinese silk for horses, wool and silver.',
      'Baghdad, capital of the Abbasid caliphate. Silk, spices and paper were sold in its markets.',
      'Constantinople, the western end. Silk, spices and dyes reached Byzantine buyers, and some goods went on to Europe.',
    ][f.step],
    parts: [
      Diagram(
        things: [
          for (var i = 0; i < 5; i++)
            Prop(
              ids[i],
              i == 4 ? 'castle' : 'stall',
              label: names[i],
              at: places[i],
              tone: tone(i),
              size: f.step == i ? 1.6 : 1.2,
            ),
        ],
        links: [
          for (var i = 0; i < 4; i++)
            Link(ids[i], ids[i + 1], style: 'dashed', tone: 'muted', bend: 0.2),
        ],
        tokens: [
          if (f.step < 4)
            Token('caravan', ids[f.step], ids[f.step + 1],
                label: 'silk', tone: 'accent'),
        ],
      ),
    ],
    values: [Value('Stop', '${f.step + 1} of 5')],
  );
}