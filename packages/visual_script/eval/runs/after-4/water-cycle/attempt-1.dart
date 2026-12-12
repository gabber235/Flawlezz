import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The water cycle',
  steps: ['Evaporation', 'Condensation', 'Precipitation', 'Runoff'],
  look: 'field',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';
  String lk(int i) => f.step == i ? 'accent' : 'muted';

  final caption = [
    'Sunlight heats the sea, and water evaporates into the air as vapour.',
    'The vapour cools high in the air and condenses into droplets that form clouds.',
    'Clouds drift over the mountains, where the water falls as rain.',
    'Rain runs off the mountains into rivers that flow back to the sea.',
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      Diagram(
        things: [
          Node('sea', 'Sea', at: P(0, 2), shape: 'pill', tone: hi(0)),
          Prop('cloud', 'cloud', label: 'Clouds', at: P(2, 0), tone: hi(1)),
          Prop('mtn', 'mountain', label: 'Mountains', at: P(4, 1.5), tone: hi(2)),
          Node('river', 'River', at: P(2.5, 3), shape: 'pill', tone: hi(3)),
        ],
        links: [
          Link('sea', 'cloud', label: 'evaporate', tone: lk(0)),
          Link('cloud', 'mtn', label: 'rain', tone: lk(2)),
          Link('mtn', 'river', label: 'runoff', tone: lk(3)),
          Link('river', 'sea', label: 'flows back', tone: lk(3), bend: 0.3),
        ],
        tokens: [
          if (f.step == 0) Token('vapour', 'sea', 'cloud', label: 'H2O', tone: 'accent'),
          if (f.step == 2) Token('drop', 'cloud', 'mtn', label: 'rain', tone: 'accent'),
          if (f.step == 3) Token('flow', 'mtn', 'river', label: 'water', tone: 'accent'),
        ],
      ),
    ],
  );
}