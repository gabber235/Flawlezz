import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Blood through the heart',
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
  const parts = ['rightAtrium', 'rightVentricle', 'pulmonaryArtery', 'leftAtrium', 'leftVentricle', 'aorta'];
  const labels = ['Right atrium', 'Right ventricle', 'Pulmonary artery', 'Left atrium', 'Left ventricle', 'Aorta'];
  const captions = [
    'Oxygen-poor blood returns from the body to the right atrium through the vena cava.',
    'The right atrium squeezes blood into the right ventricle.',
    'The right ventricle pumps blood through the pulmonary artery to the lungs.',
    'In the lungs blood picks up oxygen and returns through the pulmonary veins.',
    'The left atrium fills with oxygen-rich blood and pushes it into the left ventricle.',
    'The left ventricle pumps blood through the aorta to the whole body.',
  ];
  final step = f.step;

  return Scene(
    caption: captions[step],
    parts: [
      Diagram(
        things: [
          Subject(
            'h',
            'human-heart',
            at: P(0, 0),
            size: 3.4,
            spots: [Spot(parts[step], label: labels[step], tone: 'accent')],
          ),
          Prop('body', 'person', label: 'Body', at: P(-3.2, 0.4), size: 1.6,
              tone: step == 0 || step == 5 ? 'accent' : 'main'),
          Prop('lungs', 'lungs', label: 'Lungs', at: P(3.2, -1.2), size: 1.8,
              tone: step == 2 || step == 3 ? 'accent' : 'main'),
        ],
        links: [
          Link('body', 'h.svcTop', label: 'vena cava', bend: 0.2),
          Link('h.lungArteryLeft', 'lungs', label: 'pulmonary artery'),
          Link('lungs', 'h.lungVeins', label: 'pulmonary veins'),
          Link('h.aortaTop', 'body', label: 'aorta', bend: 0.2),
        ],
        tokens: [
          if (step == 0) Token('blood', 'body', 'h.svcTop', label: 'CO2', tone: 'other'),
          if (step == 2) Token('blood', 'h.lungArteryLeft', 'lungs', label: 'CO2', tone: 'other'),
          if (step == 3) Token('blood', 'lungs', 'h.lungVeins', label: 'O2', tone: 'good'),
          if (step == 5) Token('blood', 'h.aortaTop', 'body', label: 'O2', tone: 'good'),
        ],
      ),
    ],
    values: [Value('Chamber', labels[step])],
  );
}