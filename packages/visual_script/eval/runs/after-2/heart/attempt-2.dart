import 'package:visual/visual.dart';

const edges = [
  ['body', 'ra'],
  ['ra', 'rv'],
  ['rv', 'lungs'],
  ['lungs', 'la'],
  ['la', 'lv'],
  ['lv', 'body'],
];

Visual visual() => Visual(
  title: 'Blood flow through the heart',
  steps: [
    'Body',
    'Right atrium',
    'Right ventricle',
    'Lungs',
    'Left atrium',
    'Left ventricle',
    'Back to body',
  ],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;
  String hi(int i) => s == i ? 'accent' : 'main';

  final captions = [
    'Oxygen-poor blood returns from the body to the right atrium.',
    'The right atrium pushes blood into the right ventricle.',
    'The right ventricle pumps blood through the pulmonary artery to the lungs.',
    'In the lungs, blood picks up oxygen and returns through the pulmonary veins.',
    'The left atrium fills with oxygen-rich blood from the lungs.',
    'The left ventricle pumps oxygen-rich blood out through the aorta to the body.',
    'The blood reaches the body and the cycle begins again.',
  ];

  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: <Thing>[
          Prop('body', 'person', label: 'Body', at: P(0, 1), tone: hi(0)),
          Node('ra', 'Right atrium', sub: 'oxygen-poor', at: P(1, 0), shape: 'round', tone: hi(1)),
          Node('rv', 'Right ventricle', sub: 'oxygen-poor', at: P(3.2, 0), shape: 'round', tone: hi(2)),
          Node('lungs', 'Lungs', sub: 'gas exchange', at: P(4.4, 1), shape: 'round', tone: hi(3)),
          Node('la', 'Left atrium', sub: 'oxygen-rich', at: P(3.2, 2), shape: 'round', tone: hi(4)),
          Node('lv', 'Left ventricle', sub: 'oxygen-rich', at: P(1, 2), shape: 'round', tone: hi(5)),
        ],
        links: <Link>[
          Link('body', 'ra', label: 'vena cava'),
          Link('ra', 'rv', label: 'tricuspid'),
          Link('rv', 'lungs', label: 'pulmonary artery'),
          Link('lungs', 'la', label: 'pulmonary veins'),
          Link('la', 'lv', label: 'mitral'),
          Link('lv', 'body', label: 'aorta'),
        ],
        tokens: <Token>[
          if (s < 6)
            Token(
              'blood',
              edges[s][0],
              edges[s][1],
              label: 'blood',
              tone: 'accent',
            ),
        ],
      ),
    ],
    values: [Value('Stage', s + 1)],
  );
}