import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Blood through the heart',
  steps: ['Body to right atrium', 'Right ventricle', 'Lungs', 'Left atrium', 'Left ventricle', 'Back to the body'],
  look: 'body',
);

Scene frame(Frame f) {
  final s = f.step;
  const captions = [
    'Oxygen-poor blood returns from the body through the vena cava into the right atrium.',
    'The right ventricle squeezes and pushes the blood to the lungs.',
    'In the lungs, the blood drops off carbon dioxide and picks up oxygen.',
    'Oxygen-rich blood flows from the lungs into the left atrium.',
    'The thick left ventricle squeezes and pumps the blood out of the heart.',
    'The aorta carries oxygen-rich blood to the whole body.',
  ];
  final spotIds = ['rightAtrium', 'rightVentricle', null, 'leftAtrium', 'leftVentricle', 'aorta'];
  final spotLabels = ['Right atrium', 'Right ventricle', null, 'Left atrium', 'Left ventricle', 'Aorta'];
  final beat = (s == 1 || s == 4 || s == 5) ? 1.0 : 0.0;
  final rich = s >= 3;

  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: [
          Subject(
            'h',
            'human-heart',
            at: P(2, 2),
            size: 3.4,
            spots: [
              if (spotIds[s] != null)
                Spot(spotIds[s]!, label: spotLabels[s]!, tone: 'accent'),
            ],
            params: [Param('beat', beat)],
          ),
          Prop('body', 'person', label: 'Body', at: P(-0.6, 2.4), size: 1.4,
              tone: (s == 0 || s == 5) ? 'accent' : 'main'),
          Prop('lungs', 'lungs', label: 'Lungs', at: P(4.6, 0.6), size: 1.4,
              tone: s == 2 ? 'accent' : 'main'),
        ],
        links: [
          Link('body', 'h.svcTop', label: 'veins', bend: 0.2),
          Link('h.lungArteryRight', 'lungs', label: 'arteries'),
          Link('lungs', 'h.lungVeins', label: 'veins'),
          Link('h.aortaTop', 'body', label: 'aorta', bend: 0.2),
        ],
        tokens: [
          if (s == 0) Token('blood', 'body', 'h.svcTop', label: 'CO2', tone: 'other'),
          if (s == 1) Token('blood', 'h.lungArteryRight', 'lungs', label: 'CO2', tone: 'other'),
          if (s == 2) Token('blood', 'lungs', 'h.lungVeins', label: 'O2', tone: 'good'),
          if (s == 5) Token('blood', 'h.aortaTop', 'body', label: 'O2', tone: 'good'),
        ],
      ),
    ],
    values: [
      Value('Blood', s < 2 ? 'oxygen-poor' : s == 2 ? 'gaining oxygen' : 'oxygen-rich'),
      Value('Ventricles', beat > 0 ? 'squeezing' : 'filling'),
    ],
  );
}