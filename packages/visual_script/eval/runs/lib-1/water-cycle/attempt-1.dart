import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The water cycle',
  steps: ['Evaporation', 'Condensation', 'Rain', 'Runoff'],
  look: 'sky',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';
  return Scene(
    caption: [
      'Heat from the sun turns water at the surface of the sea into vapour.',
      'The vapour rises, cools and condenses into clouds.',
      'Clouds drop rain over the mountains.',
      'Rivers carry the water back down to the sea.',
    ][f.step],
    parts: [
      Diagram(
        things: [
          Prop('sun', 'sun', label: 'Sun', at: P(0, 0), size: 1),
          Prop('cloud', 'cloud', label: 'Cloud', at: P(3, 0.6), tone: hi(1)),
          Prop('mtn', 'mountain', label: 'Mountains', at: P(5.6, 2.4), size: 1.8, tone: hi(2)),
          Blob('sea', label: 'Sea', at: P(2.5, 4.4), w: 6, h: 2.4, tone: hi(0)),
        ],
        links: [
          Link('sea', 'cloud', label: 'Evaporation', tone: hi(0)),
          Link('cloud', 'mtn', label: 'Rain', tone: hi(2)),
          Link('mtn', 'sea', label: 'River', tone: hi(3), bend: 0.3),
        ],
        tokens: [
          if (f.step == 0) Token('vapour', 'sea', 'cloud', label: 'vapour', tone: 'accent'),
          if (f.step == 2) Token('drop', 'cloud', 'mtn', label: 'rain', tone: 'accent'),
          if (f.step == 3) Token('water', 'mtn', 'sea', label: 'water', tone: 'accent'),
        ],
      ),
    ],
  );
}