import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Blood flow through the heart',
  steps: [
    'From the body',
    'Right ventricle',
    'Through the lungs',
    'Left atrium',
    'Left ventricle',
    'Back to the body',
  ],
  look: 'body',
);

Scene frame(Frame f) {
  final s = f.step;
  final parts = <String?>['rightAtrium', 'rightVentricle', null, 'leftAtrium', 'leftVentricle', 'aorta'];
  final names = ['Right atrium', 'Right ventricle', '', 'Left atrium', 'Left ventricle', 'Aorta'];
  final captions = [
    'Oxygen-poor blood returns from the body into the right atrium.',
    'The right ventricle squeezes and pumps the blood to the lungs.',
    'In the lungs, the blood picks up oxygen and gives off carbon dioxide.',
    'Oxygen-rich blood returns from the lungs into the left atrium.',
    'The left ventricle squeezes and drives the blood up the aorta.',
    'The aorta carries oxygen-rich blood out to the whole body.',
  ];
  final beat = (s == 1 || s == 4) ? 1.0 : 0.0;
  final rich = s >= 3;

  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: [
          Prop('body', 'person', label: 'Body', at: P(-0.6, 2.2), size: 1.4,
              tone: (s == 0 || s == 5) ? 'accent' : 'main'),
          Subject('h', 'human-heart', at: P(2.4, 1.6), size: 3.2,
              spots: [if (parts[s] != null) Spot(parts[s]!, label: names[s], tone: 'accent')],
              params: [Param('beat', beat)]),
          Prop('lungs', 'lungs', label: 'Lungs', at: P(5.2, 0.4), size: 1.4,
              tone: s == 2 ? 'accent' : 'main'),
        ],
        links: [
          Link('body', 'h.svcTop', label: 'veins', bend: 0.2),
          Link('h.lungArteryRight', 'lungs', bend: 0.2),
          Link('lungs', 'h.lungVeins', bend: 0.2),
          Link('h.aortaTop', 'body', label: 'aorta', bend: 0.2),
        ],
        tokens: [
          if (s == 0) Token('blood', 'body', 'h.svcTop', label: 'CO2', tone: 'other'),
          if (s == 1) Token('blood', 'h.lungArteryRight', 'lungs', label: 'CO2', tone: 'other'),
          if (s == 2 || s == 3) Token('blood', 'lungs', 'h.lungVeins', label: 'O2', tone: 'good'),
          if (s == 4 || s == 5) Token('blood', 'h.aortaTop', 'body', label: 'O2', tone: 'good'),
        ],
      ),
    ],
    values: [
      Value('Blood', rich ? 'oxygen-rich' : 'oxygen-poor'),
      Value('Ventricles', beat == 1.0 ? 'squeezing' : 'relaxed'),
    ],
  );
}