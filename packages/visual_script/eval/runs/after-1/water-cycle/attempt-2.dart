import 'package:visual/visual.dart';

const stages = ['Evaporation', 'Condensation', 'Rain over mountains', 'Rivers flow to sea'];

const stageValues = ['Evaporation', 'Condensation', 'Mountain rain', 'Rivers to sea'];

const captions = [
  'The sun heats the sea, and water evaporates into the air as vapour.',
  'Vapour rises, cools and condenses into tiny droplets that form clouds.',
  'Clouds carry moisture over the mountains, where it falls as rain.',
  'Rain collects in rivers that flow back down to the sea.',
];

Visual visual() => Visual(
  title: 'The water cycle',
  steps: stages,
  look: 'field',
);

Scene frame(Frame f) {
  final s = f.step;

  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: [
          Prop('sun', 'sun', label: 'Sun', at: P(0, 0),
              tone: s == 0 ? 'accent' : 'muted'),
          Prop('cloud', 'cloud', label: 'Cloud', at: P(2.5, 0),
              tone: s == 1 ? 'accent' : 'main'),
          Prop('mountain', 'mountain', label: 'Mountains', at: P(5, 1.5),
              tone: s == 2 ? 'accent' : 'main'),
          Blob('sea', label: 'Sea', w: 4, h: 1.4, at: P(2.5, 3.5),
              tone: s == 0 ? 'accent' : 'main'),
        ],
        links: [
          Link('sea', 'cloud', label: 'up', bend: 0.2,
              tone: s == 0 ? 'accent' : 'muted'),
          Link('cloud', 'mountain', label: 'wind', bend: 0.2,
              tone: s == 2 ? 'accent' : 'muted'),
          if (s == 3)
            Link('mountain', 'sea', label: 'river', bend: 0.2, tone: 'good'),
        ],
        tokens: [
          if (s == 0) Token('vap', 'sea', 'cloud', label: 'vapour', tone: 'accent'),
          if (s == 2) Token('rain', 'cloud', 'mountain', label: 'rain', tone: 'accent'),
          if (s == 3) Token('river', 'mountain', 'sea', label: 'river', tone: 'good'),
        ],
      ),
    ],
    values: [
      Value('Stage', stageValues[s]),
    ],
  );
}