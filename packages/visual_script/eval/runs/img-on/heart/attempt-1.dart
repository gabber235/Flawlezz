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
  final s = f.step;
  final beat = (s == 2 || s == 5) ? 1.0 : 0.0;
  final spot = ['rightAtrium', 'rightVentricle', 'rightVentricle', 'leftAtrium', 'leftVentricle', 'leftVentricle'][s];
  final spotLabel = ['Right atrium', 'Right ventricle', 'Right ventricle', 'Left atrium', 'Left ventricle', 'Left ventricle'][s];
  final tokens = <Token>[
    if (s == 0) Token('in', 'body', 'h.svcTop', label: 'O2-poor', tone: 'other'),
    if (s == 2) Token('toLungs', 'h.lungArteryRight', 'lungs', label: 'O2-poor', tone: 'other'),
    if (s == 3) Token('fromLungs', 'lungs', 'h.lungVeins', label: 'O2-rich', tone: 'good'),
    if (s == 5) Token('out', 'h.aortaTop', 'body', label: 'O2-rich', tone: 'good'),
  ];

  return Scene(
    caption: [
      'Oxygen-poor blood returns from the body and enters the right atrium.',
      'The blood passes down into the right ventricle.',
      'The right ventricle pumps the blood to the lungs to pick up oxygen.',
      'Oxygen-rich blood returns from the lungs to the left atrium.',
      'The blood fills the left ventricle.',
      'The left ventricle pumps oxygen-rich blood through the aorta to the body.',
    ][s],
    parts: [
      Diagram(
        things: [
          Subject('h', 'human-heart', at: P(2, 2), size: 3.4,
              spots: <Spot>[Spot(spot, label: spotLabel, tone: 'accent')],
              params: [Param('beat', beat)]),
          Prop('lungs', 'lungs', label: 'Lungs', at: P(5, 0.2), size: 1.4,
              tone: (s == 2 || s == 3) ? 'accent' : 'main'),
          Prop('body', 'person', label: 'Body', at: P(-1, 2.4), size: 1.4,
              tone: (s == 0 || s == 5) ? 'accent' : 'main'),
        ],
        links: [
          Link('body', 'h.svcTop', label: 'veins', bend: 0.2),
          Link('h.aortaTop', 'body', label: 'aorta', bend: 0.2),
          Link('h.lungArteryRight', 'lungs', label: 'to lungs'),
          Link('lungs', 'h.lungVeins', label: 'from lungs'),
        ],
        tokens: tokens,
      ),
    ],
    values: [
      Value('Blood', (s <= 2) ? 'oxygen-poor' : 'oxygen-rich'),
      Value('Ventricles', beat == 1 ? 'squeezing' : 'relaxed'),
    ],
  );
}