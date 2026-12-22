import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Blood through the heart',
  steps: [
    'Body to right atrium',
    'Right ventricle to lungs',
    'Through the lungs',
    'Left atrium',
    'Left ventricle',
    'Back to the body',
  ],
  look: 'body',
);

Scene frame(Frame f) {
  final s = f.step;
  final rich = s >= 2;

  final List<List<String>?> spotPairs = [
    ['rightAtrium', 'Right atrium'],
    ['rightVentricle', 'Right ventricle'],
    null,
    ['leftAtrium', 'Left atrium'],
    ['leftVentricle', 'Left ventricle'],
    ['aorta', 'Aorta'],
  ];
  final pair = spotPairs[s];
  final spots = pair == null
      ? <Spot>[]
      : <Spot>[Spot(pair[0], label: pair[1], tone: 'accent')];

  final routes = [
    ['body', 'h.svcTop'],
    ['h.lungArteryRight', 'lungs'],
    ['lungs', 'h.lungVeins'],
    ['lungs', 'h.lungVeins'],
    ['lungs', 'h.lungVeins'],
    ['h.aortaTop', 'body'],
  ];
  final route = routes[s];

  final beat = (s == 1 || s == 4) ? 1.0 : 0.0;

  return Scene(
    caption: [
      'Oxygen-poor blood returns from the body to the right atrium.',
      'The right ventricle pumps it through the pulmonary artery to the lungs.',
      'In the lungs, the blood picks up oxygen and returns as oxygen-rich blood.',
      'The left atrium receives oxygen-rich blood from the lungs.',
      'The left ventricle squeezes, pushing blood into the aorta.',
      'The aorta carries oxygen-rich blood to the whole body.',
    ][s],
    parts: [
      Diagram(
        things: [
          Subject('h', 'human-heart', at: P(3, 2), size: 3.2,
              spots: spots, params: [Param('beat', beat)]),
          Prop('body', 'person', label: 'Body', at: P(0.5, 2), size: 1.4,
              tone: (s == 0 || s == 5) ? 'accent' : 'main'),
          Prop('lungs', 'lungs', label: 'Lungs', at: P(6, 0.6), size: 1.4,
              tone: s == 2 ? 'accent' : 'main'),
        ],
        links: [
          Link('body', 'h.svcTop', label: 'veins', bend: 0.2),
          Link('h.lungArteryRight', 'lungs', label: 'lung artery'),
          Link('lungs', 'h.lungVeins', label: 'lung veins'),
          Link('h.aortaTop', 'body', label: 'aorta', bend: 0.2),
        ],
        tokens: [
          Token('blood', route[0], route[1],
              label: rich ? 'O2' : 'CO2',
              tone: rich ? 'good' : 'other'),
        ],
      ),
    ],
    values: [
      Value('Blood', rich ? 'oxygen-rich' : 'oxygen-poor'),
    ],
  );
}