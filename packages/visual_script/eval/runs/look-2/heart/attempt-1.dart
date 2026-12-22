import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Blood through the heart',
  steps: [
    'Body',
    'Right atrium',
    'Right ventricle',
    'Lungs',
    'Left atrium',
    'Left ventricle',
    'Back to the body',
  ],
  look: 'body',
);

Scene frame(Frame f) {
  final s = f.step;
  final stages = ['body', 'ra', 'rv', 'lungs', 'la', 'lv', 'body'];
  final pairs = [
    ['body', 'ra'],
    ['ra', 'rv'],
    ['rv', 'lungs'],
    ['lungs', 'la'],
    ['la', 'lv'],
    ['lv', 'body'],
    ['lv', 'body'],
  ];
  final captions = [
    'Oxygen-poor blood returns from the body to the right atrium.',
    'The right atrium fills and pushes blood into the right ventricle.',
    'The right ventricle pumps blood to the lungs.',
    'In the lungs, blood releases carbon dioxide and picks up oxygen.',
    'Oxygen-rich blood returns to the left atrium.',
    'The left ventricle pumps blood out through the aorta.',
    'The blood reaches the body, and the cycle repeats.',
  ];
  final rich = !(s >= 0 && s <= 2);
  String hi(String id) => stages[s] == id ? 'accent' : 'main';
  final pair = pairs[s];

  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: [
          Prop('body', 'person', label: 'Body', at: P(0, 2), size: 1.4, tone: hi('body')),
          Node('ra', 'Right atrium', at: P(2, 1), shape: 'round', tone: hi('ra')),
          Node('rv', 'Right ventricle', at: P(2, 3), shape: 'round', tone: hi('rv')),
          Prop('lungs', 'lungs', label: 'Lungs', at: P(4.6, 1), size: 1.6, tone: hi('lungs')),
          Node('la', 'Left atrium', at: P(7, 1), shape: 'round', tone: hi('la')),
          Node('lv', 'Left ventricle', at: P(7, 3), shape: 'round', tone: hi('lv')),
        ],
        links: [
          Link('body', 'ra', label: 'veins', bend: 0.2),
          Link('ra', 'rv'),
          Link('rv', 'lungs', label: 'pulmonary artery'),
          Link('lungs', 'la', label: 'pulmonary veins'),
          Link('la', 'lv'),
          Link('lv', 'body', label: 'aorta', bend: 0.3),
        ],
        tokens: [
          Token('blood', pair[0], pair[1],
              at: 0.5,
              label: rich ? 'O2' : 'CO2',
              tone: rich ? 'good' : 'bad'),
        ],
      ),
    ],
    values: [
      Value('Blood', rich ? 'oxygen-rich' : 'oxygen-poor'),
    ],
  );
}