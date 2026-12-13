import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Blood through the heart',
  steps: [
    'Body to right atrium',
    'Right ventricle to lungs',
    'Lungs to left atrium',
    'Left ventricle to body',
  ],
  look: 'body',
);

Scene frame(Frame f) {
  final poor = f.step < 2;
  final spots = [
    Spot('rightAtrium', label: 'Right atrium', tone: 'accent'),
    Spot('rightVentricle', label: 'Right ventricle', tone: 'accent'),
    Spot('leftAtrium', label: 'Left atrium', tone: 'accent'),
    Spot('leftVentricle', label: 'Left ventricle', tone: 'accent'),
  ];
  final routes = [
    ['body', 'h.svcTop'],
    ['h.lungArteryRight', 'lungs'],
    ['lungs', 'h.lungVeins'],
    ['h.aortaTop', 'body'],
  ];
  return Scene(
    caption: [
      'Oxygen-poor blood returns from the body to the right atrium.',
      'The right ventricle pumps it to the lungs to pick up oxygen.',
      'Oxygen-rich blood returns from the lungs to the left atrium.',
      'The left ventricle pumps it through the aorta to the whole body.',
    ][f.step],
    parts: [
      Diagram(
        things: [
          Subject('h', 'human-heart', at: P(0, 0), size: 3.4,
              spots: [spots[f.step]],
              params: [Param('beat', f.step == 1 || f.step == 3 ? 1.0 : 0.0)]),
          Prop('body', 'person', label: 'Body', at: P(-2.2, 2), size: 1.4,
              tone: f.step == 0 || f.step == 3 ? 'accent' : 'main'),
          Prop('lungs', 'lungs', label: 'Lungs', at: P(2.8, -1.4), size: 1.4,
              tone: f.step == 1 || f.step == 2 ? 'accent' : 'main'),
        ],
        links: [
          Link('body', 'h.svcTop', bend: 0.2),
          Link('h.lungArteryRight', 'lungs', bend: 0.2),
          Link('lungs', 'h.lungVeins', bend: 0.2),
          Link('h.aortaTop', 'body', bend: 0.2),
        ],
        tokens: [
          Token('blood', routes[f.step][0], routes[f.step][1],
              label: poor ? 'CO2' : 'O2',
              tone: poor ? 'other' : 'good'),
        ],
      ),
    ],
    values: [
      Value('Blood', poor ? 'oxygen-poor' : 'oxygen-rich'),
      Value('Ventricles', f.step == 1 || f.step == 3 ? 'squeezing' : 'filling'),
    ],
  );
}