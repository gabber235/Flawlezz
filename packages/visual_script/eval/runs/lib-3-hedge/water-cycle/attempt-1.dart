import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The water cycle',
  steps: ['Evaporation', 'Condensation', 'Precipitation', 'Runoff'],
  look: 'sky',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';
  final caption = [
    'The sun heats the sea and water evaporates into the air as vapour.',
    'The vapour rises, cools and condenses into droplets that form clouds.',
    'Clouds drop rain over the mountains, where moist air is forced upward and cooled.',
    'Rivers carry the water back down to the sea, and the cycle begins again.',
  ][f.step];
  final names = ['Evaporation', 'Condensation', 'Precipitation', 'Runoff'];

  return Scene(
    caption: caption,
    parts: [
      Diagram(
        things: [
          Prop('sun', 'sun', label: 'Sun', at: P(0, 0), size: 1.2, tone: 'other'),
          Blob('sea', label: 'Sea', at: P(2, 4), w: 4, h: 2, tone: hi(0)),
          Prop('cloud', 'cloud', label: 'Cloud', at: P(3.5, 0.8), size: 1.5, tone: hi(1)),
          Prop('mtn', 'mountain', label: 'Mountains', at: P(6.5, 3), size: 2, tone: hi(2)),
          Node('river', 'River', at: P(4.5, 3.5), shape: 'pill', tone: hi(3)),
        ],
        links: [
          Link('sea', 'cloud', label: 'vapour', bend: 0.2),
          Link('cloud', 'mtn', label: 'rain'),
          Link('mtn', 'river', label: 'runoff'),
          Link('river', 'sea', label: 'to sea', bend: 0.2),
        ],
        tokens: [
          if (f.step == 0) Token('vap', 'sea', 'cloud', label: 'H2O', tone: 'accent'),
          if (f.step == 1) Token('drop', 'sea', 'cloud', label: 'H2O', tone: 'accent'),
          if (f.step == 2) Token('rain', 'cloud', 'mtn', label: 'rain', tone: 'accent'),
          if (f.step == 3) Token('flow', 'mtn', 'river', label: 'water', tone: 'accent'),
          if (f.step == 3) Token('back', 'river', 'sea', label: 'water', tone: 'accent'),
        ],
      ),
    ],
    values: [Value('Stage', names[f.step])],
  );
}