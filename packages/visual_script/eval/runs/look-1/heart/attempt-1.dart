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
    'Back to the body',
  ],
  look: 'body',
);

Scene frame(Frame f) {
  const order = ['body', 'ra', 'rv', 'lungs', 'la', 'lv', 'body'];
  String t(String id) => order[f.step] == id ? 'accent' : 'main';

  return Scene(
    caption: [
      'Oxygen-poor blood leaves the body and returns through the veins to the heart.',
      'The right atrium receives the blood and pushes it into the right ventricle.',
      'The right ventricle pumps the blood through the pulmonary artery to the lungs.',
      'In the lungs, the blood picks up oxygen and releases carbon dioxide.',
      'Oxygen-rich blood returns through the pulmonary veins to the left atrium.',
      'The left ventricle pumps the blood out through the aorta to the body.',
      'The blood delivers oxygen to the body and returns as oxygen-poor blood.',
    ][f.step],
    parts: [
      Diagram(
        layout: 'ring',
        things: [
          Node('body', 'Body', tone: t('body')),
          Node('ra', 'Right atrium', tone: t('ra')),
          Node('rv', 'Right ventricle', tone: t('rv')),
          Prop('lungs', 'lungs', label: 'Lungs', size: 1.6, tone: t('lungs')),
          Node('la', 'Left atrium', tone: t('la')),
          Node('lv', 'Left ventricle', tone: t('lv')),
        ],
        links: [
          Link('body', 'ra', label: 'veins'),
          Link('ra', 'rv'),
          Link('rv', 'lungs', label: 'pulm. artery'),
          Link('lungs', 'la', label: 'pulm. veins'),
          Link('la', 'lv'),
          Link('lv', 'body', label: 'aorta', bend: 0.3),
        ],
        tokens: [
          if (f.step > 0)
            Token('blood', order[f.step - 1], order[f.step],
                label: 'blood', tone: 'accent'),
        ],
      ),
    ],
  );
}