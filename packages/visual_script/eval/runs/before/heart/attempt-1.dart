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
  inputs: [],
);

const _stageNodes = ['body', 'ra', 'rv', 'lungs', 'la', 'lv', 'body'];
const _stageRoutes = ['r0', 'r1', 'r2', 'r3', 'r4', 'r5', 'r5'];

const _captions = [
  'Deoxygenated blood leaves the body and travels toward the right atrium.',
  'The right atrium receives deoxygenated blood and passes it to the right ventricle.',
  'The right ventricle pumps deoxygenated blood to the lungs through the pulmonary artery.',
  'In the lungs, blood picks up oxygen and releases carbon dioxide.',
  'Oxygenated blood returns from the lungs to the left atrium through the pulmonary veins.',
  'The left ventricle pumps oxygenated blood out through the aorta.',
  'Oxygenated blood reaches the body, where it delivers oxygen to the tissues before the cycle repeats.',
];

List<Rect> _nodes(int s) {
  Rect box(String id, P p, double w, double h) => Rect(
        id,
        p,
        w,
        h,
        tone: _stageNodes[s] == id ? 'accent' : 'main',
        fill: false,
      );
  return [
    box('body', P(4, 40), 26, 30),
    box('ra', P(54, 14), 22, 18),
    box('la', P(84, 14), 22, 18),
    box('rv', P(54, 50), 22, 22),
    box('lv', P(84, 50), 22, 22),
    box('lungs', P(130, 30), 26, 40),
  ];
}

List<Seg> _route(String id, List<P> pts, int s, String base) {
  final tone = _stageRoutes[s] == id ? 'accent' : base;
  final out = <Seg>[];
  for (var i = 0; i < pts.length - 1; i++) {
    out.add(Seg(
      '$id.$i',
      pts[i],
      pts[i + 1],
      tone: tone,
      arrow: i == pts.length - 2,
    ));
  }
  return out;
}

Scene frame(Frame f) {
  final s = f.step;
  final oxygen = s <= 2 ? 'Low' : (s == 3 ? 'Exchanging' : 'High');

  return Scene(
    caption: _captions[s],
    parts: [
      Sketch([
        ..._nodes(s),
        ..._route('r0', [P(30, 50), P(50, 50), P(50, 23), P(54, 23)], s, 'bad'),
        ..._route('r1', [P(65, 32), P(65, 50)], s, 'bad'),
        ..._route('r2', [P(65, 72), P(65, 80), P(143, 80), P(143, 70)], s, 'bad'),
        ..._route('r3', [P(130, 35), P(118, 35), P(118, 23), P(106, 23)], s, 'good'),
        ..._route('r4', [P(95, 32), P(95, 50)], s, 'good'),
        ..._route('r5', [P(95, 72), P(95, 88), P(17, 88), P(17, 70)], s, 'good'),
        Label('body_l', P(17, 55), 'Body'),
        Label('ra_l', P(65, 23), 'RA'),
        Label('la_l', P(95, 23), 'LA'),
        Label('rv_l', P(65, 61), 'RV'),
        Label('lv_l', P(95, 61), 'LV'),
        Label('lungs_l', P(143, 50), 'Lungs'),
      ]),
    ],
    values: [
      Value('Stage', s + 1),
      Value('Oxygen', oxygen),
    ],
  );
}