import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The water cycle',
  steps: ['Evaporation', 'Condensation', 'Rain', 'River flow'],
  look: 'sky',
);

Scene frame(Frame f) {
  final captions = [
    'The sun heats the sea, and water evaporates into the air as vapour.',
    'Cooler air high up makes the vapour condense into droplets that form clouds.',
    'The droplets join and fall as rain, here over the mountains.',
    'Rain runs off the mountains into rivers, which flow back to the sea.',
  ];
  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(
        things: [
          Prop('sun', 'sun', label: 'Sun', at: P(0, 0), size: 1.2,
              tone: f.step == 0 ? 'accent' : 'main'),
          Prop('cloud', 'cloud', label: 'Cloud', at: P(3.2, 0.6), size: 1.8,
              tone: f.step == 1 || f.step == 2 ? 'accent' : 'main'),
          Prop('mountain', 'mountain', label: 'Mountains', at: P(7.5, 1.8), size: 2,
              tone: f.step == 2 ? 'accent' : 'main'),
          Blob('sea', label: 'Sea', at: P(3, 4.6), w: 6, h: 2.4,
              tone: f.step == 0 || f.step == 3 ? 'accent' : 'other'),
        ],
        links: [
          Link('sea', 'cloud', style: 'dashed', bend: 0.2,
              tone: f.step == 0 || f.step == 1 ? 'accent' : 'muted'),
          Link('cloud', 'mountain', style: 'dashed',
              tone: f.step == 2 ? 'accent' : 'muted'),
          Link('mountain', 'sea', label: 'river', bend: 0.3,
              tone: f.step == 3 ? 'accent' : 'muted'),
        ],
        tokens: [
          if (f.step == 0) Token('vap', 'sea', 'cloud', label: 'vapour', tone: 'accent'),
          if (f.step == 1) Token('drop', 'sea', 'cloud', label: 'drops'),
          if (f.step == 2) Token('rain', 'cloud', 'mountain', label: 'rain', tone: 'accent'),
          if (f.step == 3) Token('water', 'mountain', 'sea', label: 'river', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Stage', ['Evaporation', 'Condensation', 'Precipitation', 'Runoff'][f.step]),
    ],
  );
}