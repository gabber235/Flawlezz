import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The water cycle',
  steps: ['Evaporation', 'Condensation', 'Precipitation', 'Runoff'],
  look: 'sky',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';
  final captions = [
    'Heat from the sun turns water at the surface of the sea into vapour.',
    'Rising vapour cools and condenses around dust into droplets that form clouds.',
    'The clouds drop rain, which falls heaviest over the mountains.',
    'Rivers carry the rainwater downhill and back to the sea.',
  ];
  final routes = [
    ['sea', 'cloud'],
    ['sea', 'cloud'],
    ['cloud', 'mount'],
    ['mount', 'sea'],
  ];
  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(
        things: [
          Prop('sun', 'sun', label: 'Sun', at: P(0, 0), size: 1.2, tone: 'other'),
          Prop('cloud', 'cloud', label: 'Clouds', at: P(3.2, 0.6), size: 1.6, tone: hi(1)),
          Prop('mount', 'mountain', label: 'Mountains', at: P(6, 2.2), size: 2, tone: hi(2)),
          Blob('sea', label: 'Sea', at: P(2.4, 4.2), w: 6, h: 2.4, tone: hi(0)),
          Prop('river', 'drop', label: 'River', at: P(4.6, 3.1), size: 1, tone: hi(3)),
        ],
        links: [
          Link('sea', 'cloud', label: 'vapour', bend: 0.2),
          Link('cloud', 'mount', label: 'rain', bend: 0.2),
          Link('mount', 'sea', label: 'river', bend: 0.2),
        ],
        tokens: [
          Token('water', routes[f.step][0], routes[f.step][1], label: 'H2O', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Stage', ['Evaporation', 'Condensation', 'Precipitation', 'Runoff'][f.step]),
    ],
  );
}