import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The water cycle',
  steps: ['Evaporation', 'Condensation', 'Precipitation', 'Runoff'],
  look: 'sky',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';
  return Scene(
    caption: [
      'The sun heats the sea, and water evaporates into the air as vapour.',
      'The vapour rises, cools and condenses into droplets that form clouds.',
      'The clouds drift over the mountains, where the water falls as rain.',
      'Rivers carry the rainwater downhill and back to the sea.',
    ][f.step],
    parts: [
      Diagram(
        things: [
          Prop('sun', 'sun', label: 'Sun', at: P(0, 0), size: 1.2, tone: hi(0)),
          Blob('sea', label: 'Sea', at: P(1.8, 3), w: 6, h: 1.8, tone: hi(0)),
          Prop('cloud', 'cloud', label: 'Cloud', at: P(2.2, 0), size: 1.4, tone: hi(1)),
          Prop('mtn', 'mountain', label: 'Mountains', at: P(4.4, 1), size: 1.6, tone: hi(2)),
          Prop('river', 'drop', label: 'River', at: P(3.6, 2.6), tone: hi(3)),
        ],
        links: [
          Link('sea', 'cloud', label: 'evaporation', style: 'dashed'),
          Link('cloud', 'mtn', label: 'wind', style: 'dashed'),
          Link('mtn', 'sea', label: 'rivers', bend: 0.3),
        ],
        tokens: [
          if (f.step == 0) Token('vap', 'sea', 'cloud', label: 'vapour'),
          if (f.step == 2) Token('rain', 'cloud', 'mtn', label: 'rain', tone: 'good'),
          if (f.step == 3) Token('flow', 'mtn', 'sea', label: 'water', tone: 'other'),
        ],
      ),
    ],
    values: [Value('Stage', f.step + 1)],
  );
}