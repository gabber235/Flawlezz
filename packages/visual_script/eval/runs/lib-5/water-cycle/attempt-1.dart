import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The water cycle',
  steps: ['Evaporation', 'Condensation', 'Precipitation', 'Runoff to the sea'],
  look: 'sky',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';
  final route = [
    ['sea', 'cloud'],
    ['cloud', 'mtn'],
    ['mtn', 'river'],
    ['river', 'sea'],
  ][f.step];
  final caption = [
    'The sun heats the sea and water evaporates into the air as vapour.',
    'The vapour rises, cools and condenses into droplets that form clouds.',
    'The droplets grow heavy and fall as rain, often over mountains.',
    'Rain runs off through rivers back to the sea, and the cycle repeats.',
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      Diagram(
        things: [
          Prop('sun', 'sun', label: 'Sun', at: P(0, 0), size: 1, tone: hi(0)),
          Prop('cloud', 'cloud', label: 'Cloud', at: P(3, 0.6), size: 1.6, tone: hi(1) == 'accent' || hi(2) == 'accent' ? 'accent' : 'main'),
          Prop('mtn', 'mountain', label: 'Mountains', at: P(5.8, 2.2), size: 2, tone: hi(2)),
          Blob('sea', label: 'Sea', at: P(2, 4.4), w: 4.5, h: 2.2, tone: hi(0) == 'accent' || hi(3) == 'accent' ? 'accent' : 'other'),
          Node('river', 'River', at: P(4.6, 4.2), shape: 'pill', tone: hi(3)),
        ],
        links: [
          Link('sea', 'cloud', label: 'evaporation', bend: 0.2),
          Link('cloud', 'mtn', label: 'rain', bend: 0.2),
          Link('mtn', 'river', label: 'runoff'),
          Link('river', 'sea', label: 'flow back'),
        ],
        tokens: [
          Token('water', route[0], route[1], label: 'H2O', tone: 'other'),
        ],
      ),
    ],
    values: [
      Value('Stage', ['1 of 4', '2 of 4', '3 of 4', '4 of 4'][f.step]),
    ],
  );
}