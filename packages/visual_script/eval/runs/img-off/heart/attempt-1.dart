import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Blood flow through the heart',
  steps: [
    'Body to right atrium',
    'Right atrium to right ventricle',
    'Right ventricle to lungs',
    'Lungs to left atrium',
    'Left atrium to left ventricle',
    'Left ventricle to body',
  ],
  look: 'body',
);

Scene frame(Frame f) {
  final s = f.step;
  final beat = (s == 2 || s == 5) ? 1.0 : 0.0;
  final poor = s < 3;

  const spotParts = ['rightAtrium', 'rightVentricle', 'pulmonaryArtery', 'leftAtrium', 'leftVentricle', 'aorta'];
  const spotLabels = ['Right atrium', 'Right ventricle', 'Pulmonary artery', 'Left atrium', 'Left ventricle', 'Aorta'];
  const captions = [
    'Oxygen-poor blood returns from the body through the veins into the right atrium.',
    'The right atrium pushes blood into the right ventricle.',
    'The right ventricle pumps oxygen-poor blood through the pulmonary artery to the lungs.',
    'Oxygen-rich blood returns from the lungs to the left atrium.',
    'The left atrium fills the left ventricle.',
    'The left ventricle pumps oxygen-rich blood through the aorta to the whole body.',
  ];

  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: [
          Subject('h', 'human-heart',
              at: P(2, 1.6),
              size: 3.2,
              spots: [Spot(spotParts[s], label: spotLabels[s], tone: 'accent')],
              params: [Param('beat', beat)]),
          Prop('body', 'person', label: 'Body', at: P(-0.8, 1.6), size: 1.4,
              tone: (s == 0 || s == 5) ? 'accent' : 'main'),
          Prop('lungs', 'lungs', label: 'Lungs', at: P(4.8, 1.2), size: 1.6,
              tone: (s == 2 || s == 3) ? 'accent' : 'main'),
        ],
        links: [
          Link('body', 'h.svcTop', label: 'veins', bend: 0.2),
          Link('h.lungArteryRight', 'lungs', label: 'to lungs'),
          Link('lungs', 'h.lungVeins', label: 'from lungs'),
          Link('h.aortaTop', 'body', label: 'aorta', bend: 0.2),
        ],
        tokens: <Token>[
          if (s == 0) Token('blood', 'body', 'h.svcTop', label: 'CO2', tone: 'other'),
          if (s == 2) Token('blood', 'h.lungArteryRight', 'lungs', label: 'CO2', tone: 'other'),
          if (s == 3) Token('blood', 'lungs', 'h.lungVeins', label: 'O2', tone: 'bad'),
          if (s == 5) Token('blood', 'h.aortaTop', 'body', label: 'O2', tone: 'bad'),
        ],
      ),
    ],
    values: [
      Value('Blood', poor ? 'oxygen-poor' : 'oxygen-rich'),
      Value('Ventricles', beat == 1.0 ? 'squeezing' : 'relaxed'),
    ],
  );
}