import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The water cycle',
  steps: ['Evaporation', 'Condensation', 'Precipitation', 'Runoff to the sea'],
  look: 'sky',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';
  return Scene(
    caption: [
      'Sun heats the sea and water evaporates into the air as vapour.',
      'Vapour rises, cools and condenses around dust into clouds.',
      'Clouds drop rain on the mountains, where the air is forced upward.',
      'Rivers carry the water downhill back to the sea, and the cycle repeats.',
    ][f.step],
    parts: [
      Diagram(
        things: [
          Prop('sun', 'sun', label: 'Sun', at: P(0, 0), size: 1.2, tone: hi(0)),
          Prop('cloud', 'cloud', label: 'Cloud', at: P(2.5, 0.8), size: 1.8, tone: hi(1)),
          Prop('mountain', 'mountain', label: 'Mountain', at: P(5.5, 2.2), size: 2.2, tone: hi(2)),
          Blob('sea', label: 'Sea', at: P(2.5, 4.2), w: 6, h: 2.4, tone: hi(0)),
        ],
        links: [
          Link('sea', 'cloud', label: 'evaporation', tone: f.step == 0 || f.step == 1 ? 'accent' : 'muted', bend: 0.2),
          Link('cloud', 'mountain', label: 'rain', tone: f.step == 2 ? 'accent' : 'muted'),
          Link('mountain', 'sea', label: 'river', tone: f.step == 3 ? 'accent' : 'muted', bend: 0.3),
        ],
        tokens: [
          if (f.step == 0) Token('vap', 'sea', 'cloud', label: 'vapour', tone: 'accent'),
          if (f.step == 2) Token('drop', 'cloud', 'mountain', label: 'rain', tone: 'other'),
          if (f.step == 3) Token('flow', 'mountain', 'sea', label: 'water', tone: 'other'),
        ],
      ),
    ],
    values: [Value('Stage', ['Evaporation', 'Condensation', 'Precipitation', 'Runoff'][f.step])],
  );
}