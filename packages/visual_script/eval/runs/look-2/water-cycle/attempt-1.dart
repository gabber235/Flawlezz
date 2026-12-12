import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The water cycle',
  steps: ['Evaporation', 'Condensation', 'Rain over mountains', 'Rivers back to the sea'],
  look: 'sky',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';

  final captions = [
    'Heat from the sun turns water at the surface of the sea into vapour.',
    'Vapour rises, cools and condenses around dust into droplets that form clouds.',
    'Droplets merge into heavy drops that fall as rain, often over the mountains.',
    'Rain runs off the land into rivers, which flow back to the sea.',
  ];

  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(
        things: [
          Prop('sun', 'sun', label: 'Sun', at: P(0, 0), size: 1, tone: 'muted'),
          Prop('cloud', 'cloud', label: 'Cloud', at: P(3, 0.8), size: 1.6, tone: hi(1)),
          Prop('mountain', 'mountain', label: 'Mountains', at: P(6.2, 2.6), size: 2, tone: hi(2)),
          Prop('river', 'drop', label: 'River', at: P(4.4, 4.2), tone: hi(3)),
          Blob('sea', label: 'Sea', at: P(1.5, 4.2), w: 4, h: 2.4, tone: hi(0)),
        ],
        links: [
          Link('sea', 'cloud', label: 'evaporation', bend: 0.2),
          Link('cloud', 'mountain', label: 'rain', bend: 0.2),
          Link('mountain', 'river', label: 'runoff'),
          Link('river', 'sea', label: 'flows back', bend: 0.2),
        ],
        tokens: <Token>[
          if (f.step == 0) Token('vapour', 'sea', 'cloud', label: 'H2O', tone: 'accent'),
          if (f.step == 2) Token('drops', 'cloud', 'mountain', label: 'rain', tone: 'accent'),
          if (f.step == 3) Token('water', 'mountain', 'river', label: 'water', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Stage', ['Evaporation', 'Condensation', 'Precipitation', 'Runoff'][f.step]),
    ],
  );
}