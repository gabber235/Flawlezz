import 'package:visual/visual.dart';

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
);

final List<List<String>> _activeNodes = [
  ['body', 'ra'],
  ['ra', 'rv'],
  ['rv', 'lungs'],
  ['lungs', 'la'],
  ['la', 'lv'],
  ['lv', 'body'],
  ['body'],
];

final List<String> _captions = [
  'Oxygen-poor blood returns from the body to the right atrium through the veins.',
  'The right atrium pushes blood through the tricuspid valve into the right ventricle.',
  'The right ventricle pumps blood through the pulmonary artery to the lungs.',
  'In the lungs, blood picks up oxygen and returns through the pulmonary veins.',
  'Oxygen-rich blood enters the left atrium and passes through the mitral valve.',
  'The left ventricle pumps oxygen-rich blood out through the aorta to the body.',
  'The blood has reached the body again, and the cycle starts over at the right atrium.',
];

Scene frame(Frame f) {
  final s = f.step;

  String nt(String n) => _activeNodes[s].contains(n) ? 'accent' : 'main';
  String at(int i) => s == i ? 'accent' : 'muted';

  final shapes = <Shape>[
    // Body
    Rect('body', P(4, 36), 30, 30, tone: nt('body'), fill: false),
    Label('lbl_body', P(19, 51), 'Body', tone: nt('body')),

    // Lungs
    Rect('lungs', P(56, 4), 62, 14, tone: nt('lungs'), fill: false),
    Label('lbl_lungs', P(87, 11), 'Lungs', tone: nt('lungs')),

    // Heart chambers
    Rect('ra', P(56, 30), 26, 18, tone: nt('ra'), fill: false),
    Label('lbl_ra', P(69, 39), 'RA', tone: nt('ra')),
    Rect('rv', P(56, 56), 26, 18, tone: nt('rv'), fill: false),
    Label('lbl_rv', P(69, 65), 'RV', tone: nt('rv')),
    Rect('la', P(92, 30), 26, 18, tone: nt('la'), fill: false),
    Label('lbl_la', P(105, 39), 'LA', tone: nt('la')),
    Rect('lv', P(92, 56), 26, 18, tone: nt('lv'), fill: false),
    Label('lbl_lv', P(105, 65), 'LV', tone: nt('lv')),

    // Body to right atrium
    Seg('a_body_ra', P(34, 40), P(55, 38), tone: at(0), arrow: true),

    // Right atrium to right ventricle
    Seg('a_ra_rv', P(69, 48), P(69, 55), tone: at(1), arrow: true),

    // Right ventricle to lungs
    Poly('a_rv_lung', [P(82, 62), P(88, 62), P(88, 30)], tone: at(2)),
    Seg('a_rv_lung_head', P(88, 30), P(88, 20), tone: at(2), arrow: true),

    // Lungs to left atrium
    Seg('a_lung_la', P(108, 18), P(108, 29), tone: at(3), arrow: true),

    // Left atrium to left ventricle
    Seg('a_la_lv', P(105, 48), P(105, 55), tone: at(4), arrow: true),

    // Left ventricle back to body
    Poly('a_lv_body', [P(100, 74), P(100, 92), P(19, 92)], tone: at(5)),
    Seg('a_lv_body_head', P(19, 92), P(19, 68), tone: at(5), arrow: true),
  ];

  return Scene(
    caption: _captions[s],
    parts: [Sketch(shapes)],
    values: [Value('Stage', s + 1)],
  );
}