import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The water cycle',
  steps: ['Evaporation', 'Condensation', 'Precipitation', 'Runoff'],
  look: 'sky',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';
  final caption = [
    'Heat from the sun turns water at the sea surface into vapour.',
    'The vapour rises, cools and condenses into cloud droplets.',
    'Water falls as rain over the mountains.',
    'Rivers carry the rain back down to the sea.',
  ][f.step];
  return Scene(
    caption: caption,
    parts: [
      Diagram(
        things: [
          Prop('sun', 'sun', label: 'Sun', at: P(0, 0), size: 1.2, tone: hi(0)),
          Prop('cloud', 'cloud', label: 'Cloud', at: P(4, 0), size: 1.6, tone: hi(1)),
          Prop('mtn', 'mountain', label: 'Mountains', at: P(7.5, 1.5), size: 2, tone: hi(2)),
          Blob('sea', label: 'Sea', at: P(2.5, 3.5), w: 7, h: 3.2, tone: 'other'),
        ],
        links: [
          Link('sea', 'cloud', label: 'vapour', bend: 0.2, tone: hi(0)),
          Link('cloud', 'mtn', label: 'rain', bend: -0.2, tone: hi(2)),
          Link('mtn', 'sea', label: 'river', bend: 0.3, tone: f.step == 3 ? 'accent' : 'muted'),
        ],
        tokens: [
          if (f.step == 0) Token('vap', 'sea', 'cloud', label: 'H2O', tone: 'accent'),
          if (f.step == 2) Token('drop', 'cloud', 'mtn', label: 'rain', tone: 'accent'),
          if (f.step == 3) Token('flow', 'mtn', 'sea', label: 'H2O', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Stage', ['Evaporation', 'Condensation', 'Precipitation', 'Runoff'][f.step]),
    ],
  );
}