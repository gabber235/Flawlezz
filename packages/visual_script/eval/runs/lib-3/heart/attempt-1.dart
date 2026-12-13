import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Blood through the heart',
  steps: [
    'From the body',
    'Right ventricle',
    'Lungs',
    'Left atrium',
    'Left ventricle',
    'Out to the body',
  ],
  look: 'body',
);

Scene frame(Frame f) {
  final s = f.step;
  final spots = ['rightAtrium', 'rightVentricle', 'pulmonaryArtery', 'leftAtrium', 'leftVentricle', 'aorta'];
  final labels = ['Right atrium', 'Right ventricle', 'Pulmonary artery', 'Left atrium', 'Left ventricle', 'Aorta'];
  final captions = [
    'Oxygen-poor blood returns from the body to the right atrium.',
    'The right ventricle pumps it through the pulmonary artery toward the lungs.',
    'In the lungs, the blood picks up oxygen.',
    'Oxygen-rich blood returns to the left atrium.',
    'The left ventricle squeezes it into the aorta.',
    'The aorta carries oxygen-rich blood to the whole body.',
  ];
  final rich = s >= 2;
  final beat = (s == 1 || s == 4) ? 1.0 : 0.0;

  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: [
          Subject('h', 'human-heart', at: P(2, 2), size: 3.2, spots: [Spot(spots[s], label: labels[s], tone: 'accent')], params: [Param('beat', beat)]),
          Prop('lungs', 'lungs', label: 'Lungs', at: P(4.6, 0.6), size: 1.4, tone: s == 2 ? 'accent' : 'main'),
          Prop('body', 'person', label: 'Body', at: P(-0.6, 2.4), size: 1.4, tone: s == 0 || s == 5 ? 'accent' : 'main'),
        ],
        links: [
          Link('body', 'h.svcTop', label: 'veins', bend: 0.2),
          Link('h.lungArteryLeft', 'lungs'),
          Link('lungs', 'h.lungVeins'),
          Link('h.aortaTop', 'body', label: 'aorta', bend: 0.2),
        ],
        tokens: [
          if (s == 0) Token('blood', 'body', 'h.svcTop', label: 'CO2', tone: 'other'),
          if (s == 1) Token('blood', 'h.lungArteryLeft', 'lungs', label: 'CO2', tone: 'other'),
          if (s == 2 || s == 3) Token('blood', 'lungs', 'h.lungVeins', label: 'O2', tone: 'good'),
          if (s == 5) Token('blood', 'h.aortaTop', 'body', label: 'O2', tone: 'good'),
        ],
      ),
    ],
    values: [
      Value('Blood', rich ? 'oxygen-rich' : 'oxygen-poor'),
      Value('Ventricles', beat == 1.0 ? 'squeezing' : 'relaxed'),
    ],
  );
}