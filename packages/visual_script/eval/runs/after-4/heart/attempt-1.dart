import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Blood flow through the heart',
  steps: [
    'To right atrium',
    'To right ventricle',
    'To lungs',
    'To left atrium',
    'To left ventricle',
    'Back to body',
  ],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;
  final from = ['body', 'ra', 'rv', 'lungs', 'la', 'lv'][s];
  final arrive = ['ra', 'rv', 'lungs', 'la', 'lv', 'body'][s];
  final oxygenated = s >= 3;
  String hi(String id) => id == arrive ? 'accent' : 'main';

  return Scene(
    caption: [
      'Oxygen-poor blood from the body enters the right atrium.',
      'The right atrium pushes blood into the right ventricle.',
      'The right ventricle pumps blood to the lungs to pick up oxygen.',
      'Oxygen-rich blood returns from the lungs to the left atrium.',
      'The left atrium fills the left ventricle, the strongest chamber.',
      'The left ventricle pumps oxygen-rich blood out to the body.',
    ][s],
    parts: [
      Diagram(
        things: [
          Node('body', 'Body', at: P(0, 1), shape: 'round', tone: hi('body')),
          Node('ra', 'Right atrium', at: P(1, 0), shape: 'round', tone: hi('ra')),
          Node('rv', 'Right ventricle', at: P(2, 0), shape: 'round', tone: hi('rv')),
          Node('lungs', 'Lungs', at: P(3, 1), shape: 'round', tone: hi('lungs')),
          Node('la', 'Left atrium', at: P(2, 2), shape: 'round', tone: hi('la')),
          Node('lv', 'Left ventricle', at: P(1, 2), shape: 'round', tone: hi('lv')),
        ],
        links: [
          Link('body', 'ra', style: 'arrow', tone: 'bad'),
          Link('ra', 'rv', style: 'arrow', tone: 'bad'),
          Link('rv', 'lungs', style: 'arrow', tone: 'bad'),
          Link('lungs', 'la', style: 'arrow', tone: 'good'),
          Link('la', 'lv', style: 'arrow', tone: 'good'),
          Link('lv', 'body', style: 'arrow', tone: 'good'),
        ],
        tokens: [
          Token('blood', from, arrive,
              label: 'Blood', tone: oxygenated ? 'good' : 'bad'),
        ],
      ),
    ],
    values: [
      Value('Blood', oxygenated ? 'Rich in O2' : 'Low in O2'),
    ],
  );
}