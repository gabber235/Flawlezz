import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The water cycle',
  steps: ['Evaporation', 'Condensation', 'Rain', 'Rivers'],
  inputs: [],
);

Scene frame(Frame f) {
  final step = f.step;
  final cloudX = step == 1 ? 44 : 114;
  final cloudY = step == 1 ? 30 : 18;

  return Scene(
    caption: [
      'Heat from the sun turns water at the sea surface into vapour, which rises into the air.',
      'The cooling vapour condenses around tiny particles and forms droplets that gather into clouds.',
      'Air carried inland rises over the mountains, cools further, and falls as rain.',
      'Rainwater runs downhill in rivers and returns to the sea, completing the cycle.',
    ][step],
    parts: [
      Sketch([
        Rect('land', P(60, 70), 100, 30, tone: 'muted'),
        Rect('sea', P(0, 70), 60, 30, tone: 'other'),
        Poly('mountain', [P(85, 70), P(120, 28), P(160, 70)],
            tone: 'main', closed: true, fill: false),
        Label('lblSea', P(29, 62), 'Sea'),
        Label('lblMountain', P(132, 60), 'Mountain'),

        if (step <= 1)
          Seg('vapA', P(20, 66), P(20, 46),
              tone: step == 0 ? 'accent' : 'muted', arrow: true),
        if (step <= 1)
          Seg('vapB', P(38, 66), P(38, 50),
              tone: step == 0 ? 'accent' : 'muted', arrow: true),
        if (step == 0) Label('lblVapour', P(30, 38), 'Vapour'),

        if (step >= 1 && step <= 2)
          Circle('c1', P(cloudX - 6, cloudY), 6, tone: 'main'),
        if (step >= 1 && step <= 2)
          Circle('c2', P(cloudX, cloudY - 4), 8, tone: 'main'),
        if (step >= 1 && step <= 2)
          Circle('c3', P(cloudX + 7, cloudY + 1), 6, tone: 'main'),
        if (step == 1) Label('lblCloud', P(44, 10), 'Cloud'),

        if (step == 2)
          Seg('drop1', P(98, 32), P(98, 40), tone: 'other', dashed: true),
        if (step == 2)
          Seg('drop2', P(106, 30), P(106, 38), tone: 'other', dashed: true),
        if (step == 2)
          Seg('drop3', P(114, 28), P(114, 36), tone: 'other', dashed: true),

        if (step == 3)
          Poly('river', [P(112, 38), P(100, 52), P(88, 66), P(60, 76)],
              tone: 'other'),
        if (step == 3)
          Seg('flow', P(104, 46), P(96, 55), tone: 'other', arrow: true),
        if (step == 3) Label('lblRiver', P(74, 56), 'River'),
      ]),
    ],
    values: [Value('Stage', step + 1)],
  );
}