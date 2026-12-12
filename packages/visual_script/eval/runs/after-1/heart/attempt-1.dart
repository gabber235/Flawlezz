import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Blood flow through the heart',
  steps: [
    'Body to right atrium',
    'Right atrium to right ventricle',
    'Right ventricle to lungs',
    'Lungs to left atrium',
    'Left atrium to left ventricle',
    'Left ventricle back to body',
  ],
  look: 'studio',
);

const _ids = ['body', 'ra', 'rv', 'lungs', 'la', 'lv'];
const _from = ['body', 'ra', 'rv', 'lungs', 'la', 'lv'];
const _to = ['ra', 'rv', 'lungs', 'la', 'lv', 'body'];
const _captions = [
  'Deoxygenated blood returns from the body to the right atrium through the vena cava.',
  'The right atrium contracts, pushing blood through the tricuspid valve into the right ventricle.',
  'The right ventricle pumps deoxygenated blood through the pulmonary artery to the lungs.',
  'In the lungs, blood releases carbon dioxide and picks up oxygen, then returns through the pulmonary veins.',
  'The left atrium fills and pushes oxygenated blood through the mitral valve into the left ventricle.',
  'The left ventricle pumps oxygenated blood through the aorta out to the body.',
];

Scene frame(Frame f) {
  final s = f.step;
  final deoxygenated = s < 3;

  return Scene(
    caption: _captions[s],
    parts: [
      Diagram(
        things: [
          Node('body', 'Body', sub: 'tissues', tone: _to[s] == 'body' ? 'accent' : 'main'),
          Node('ra', 'Right atrium', sub: 'O2 poor', tone: _to[s] == 'ra' ? 'accent' : 'main'),
          Node('rv', 'Right ventricle', sub: 'O2 poor', tone: _to[s] == 'rv' ? 'accent' : 'main'),
          Node('lungs', 'Lungs', sub: 'gas exchange', tone: _to[s] == 'lungs' ? 'accent' : 'main'),
          Node('la', 'Left atrium', sub: 'O2 rich', tone: _to[s] == 'la' ? 'accent' : 'main'),
          Node('lv', 'Left ventricle', sub: 'O2 rich', tone: _to[s] == 'lv' ? 'accent' : 'main'),
        ],
        links: [
          for (var k = 0; k < _from.length; k++)
            Link(
              _from[k],
              _to[k],
              style: 'arrow',
              tone: k == s ? 'accent' : 'muted',
            ),
        ],
        tokens: [
          Token(
            'blood',
            _from[s],
            _to[s],
            label: 'blood',
            tone: deoxygenated ? 'bad' : 'good',
          ),
        ],
        layout: 'ring',
      ),
    ],
    values: [
      Value('Stage', '${s + 1} of 6'),
      Value('Oxygenated', s >= 3 ? 'Yes' : 'No'),
    ],
  );
}