import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The water cycle',
  steps: ['Evaporation', 'Condensation', 'Rain over mountains', 'Rivers return'],
  look: 'field',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';
  final caption = [
    'The sun heats the sea, and water evaporates into vapour.',
    'The vapour rises, cools, and condenses into clouds.',
    'Clouds drift over the mountains, and rain falls.',
    'Rivers flow down to the sea, completing the cycle.',
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      Diagram(
        things: <Thing>[
          Blob('sea', label: 'Sea', w: 3.2, h: 1.6, at: P(0.8, 1.6), tone: 'muted'),
          Prop('sun', 'sun', label: 'Sun', at: P(0, 0), tone: hi(0)),
          Prop('cloud', 'cloud', label: 'Cloud', at: P(2.2, 0.2), tone: hi(1)),
          Prop('mtn', 'mountain', label: 'Mountains', at: P(4.2, 1.2), tone: hi(2)),
          Node('river', 'River', at: P(3, 2.4), tone: hi(3)),
        ],
        links: <Link>[
          Link('sea', 'cloud', label: 'vapour', tone: hi(0)),
          Link('cloud', 'mtn', label: 'rain', tone: hi(2)),
          Link('mtn', 'river', label: 'runoff', tone: hi(3)),
          Link('river', 'sea', label: 'flows back', tone: hi(3), bend: 0.3),
        ],
        tokens: <Token>[
          if (f.step == 0) Token('vap', 'sea', 'cloud', label: 'H2O', tone: 'accent'),
          if (f.step == 2) Token('rain', 'cloud', 'mtn', label: 'rain', tone: 'accent'),
          if (f.step == 3) Token('flow', 'river', 'sea', label: 'water', tone: 'good'),
        ],
      ),
    ],
    values: [Value('Stage', '${f.step + 1} of 4')],
  );
}