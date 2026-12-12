import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The water cycle',
  steps: ['Evaporation', 'Condensation', 'Precipitation', 'Runoff'],
  look: 'field',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';
  final captions = [
    'The sun heats the sea, and water evaporates into the air as vapour.',
    'The vapour rises, cools, and condenses into droplets that form clouds.',
    'The droplets grow heavy and fall as rain over the mountains.',
    'The rain collects in rivers that flow back down to the sea.',
  ];

  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(
        things: [
          Prop('sun', 'sun', label: 'Sun', at: P(0, 0), tone: 'muted'),
          Prop('cloud', 'cloud', label: 'Cloud', at: P(1.6, 0.2), tone: hi(1)),
          Prop('mtn', 'mountain', label: 'Mountains', at: P(3.2, 1.6), tone: hi(2)),
          Prop('sea', 'ship', label: 'Sea', at: P(1.2, 2.4), tone: hi(0)),
        ],
        links: [
          Link('sea', 'cloud', label: 'Vapour', style: 'dashed', tone: hi(0)),
          Link('cloud', 'mtn', label: 'Rain', tone: hi(2)),
          Link('mtn', 'sea', label: 'River', bend: 0.3, tone: hi(3)),
        ],
        tokens: [
          if (f.step == 0) Token('vap', 'sea', 'cloud', label: 'H2O', tone: 'accent'),
          if (f.step == 2) Token('rain', 'cloud', 'mtn', label: 'drop', tone: 'accent'),
          if (f.step == 3) Token('flow', 'mtn', 'sea', label: 'flow', tone: 'good'),
        ],
      ),
    ],
    values: [Value('Stage', f.step + 1)],
  );
}