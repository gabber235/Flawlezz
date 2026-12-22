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
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';
  String lk(int i) => f.step == i ? 'accent' : 'muted';

  final captions = [
    'Deoxygenated blood returns from the body through the veins into the right atrium.',
    'The right atrium pumps blood through the tricuspid valve into the right ventricle.',
    'The right ventricle pumps blood through the pulmonary artery to the lungs.',
    'In the lungs, blood picks up oxygen and returns through the pulmonary veins to the left atrium.',
    'The left atrium pushes blood through the mitral valve into the left ventricle.',
    'The left ventricle pumps oxygenated blood through the aorta out to the body.',
  ];

  final things = <Thing>[
    Prop('body', 'person', label: 'Body', at: P(0, 1), tone: hi(5)),
    Node('ra', 'Right atrium', at: P(1.6, 0), tone: hi(0)),
    Node('rv', 'Right ventricle', at: P(3.2, 0), tone: hi(1)),
    Prop('lungs', 'cloud', label: 'Lungs', at: P(4.8, 1), tone: hi(2)),
    Node('la', 'Left atrium', at: P(3.2, 2), tone: hi(3)),
    Node('lv', 'Left ventricle', at: P(1.6, 2), tone: hi(4)),
  ];

  final links = <Link>[
    Link('body', 'ra', label: 'vena cava', tone: lk(0)),
    Link('ra', 'rv', label: 'tricuspid valve', tone: lk(1)),
    Link('rv', 'lungs', label: 'pulmonary artery', tone: lk(2)),
    Link('lungs', 'la', label: 'pulmonary vein', tone: lk(3)),
    Link('la', 'lv', label: 'mitral valve', tone: lk(4)),
    Link('lv', 'body', label: 'aorta', tone: lk(5)),
  ];

  final from = ['body', 'ra', 'rv', 'lungs', 'la', 'lv'][f.step];
  final to = ['ra', 'rv', 'lungs', 'la', 'lv', 'body'][f.step];

  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(
        things: things,
        links: links,
        tokens: [Token('blood', from, to, label: 'blood', tone: 'accent')],
      ),
    ],
    values: [Value('Stage', (f.step + 1).toDouble())],
  );
}