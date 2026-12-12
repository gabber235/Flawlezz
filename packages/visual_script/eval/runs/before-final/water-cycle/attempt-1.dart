import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The water cycle',
  steps: ['Evaporation', 'Condensation', 'Precipitation', 'Runoff'],
  inputs: <Input>[],
);

Scene frame(Frame f) {
  final s = f.step;
  final cx = s == 1 ? 58.0 : 120.0;
  final cloudTone = s == 1 ? 'accent' : 'main';

  final shapes = <Shape>[
    // Ground, sea and mountain stay the same in every step.
    Seg('ground', P(0, 82), P(160, 82), tone: 'muted'),
    Rect('sea', P(0, 82), 60, 18, tone: 'other'),
    Label('seaLabel', P(30, 92), 'Sea', tone: 'other'),
    Poly('mountain', <P>[P(100, 82), P(125, 45), P(150, 82)],
        tone: 'muted', closed: true, fill: true),
  ];

  if (s == 0) {
    shapes.addAll([
      Seg('vapour1', P(20, 78), P(20, 50), tone: 'accent', arrow: true),
      Seg('vapour2', P(45, 78), P(45, 52), tone: 'accent', arrow: true),
      Label('vapourLabel', P(33, 40), 'Vapour', tone: 'accent'),
    ]);
  }

  if (s >= 1) {
    shapes.addAll([
      Circle('c1', P(cx - 10, 30), 7, tone: cloudTone),
      Circle('c2', P(cx, 25), 9, tone: cloudTone),
      Circle('c3', P(cx + 10, 30), 7, tone: cloudTone),
      Label('cloudLabel', P(cx, 10), 'Cloud', tone: cloudTone),
    ]);
  }

  if (s == 2) {
    for (var i = 0; i < 3; i++) {
      final x = cx - 8 + i * 8.0;
      shapes.add(Seg('rain$i', P(x, 38), P(x, 50),
          tone: 'accent', dashed: true, arrow: true));
    }
  }

  if (s == 3) {
    shapes.addAll([
      Poly('river', <P>[P(118, 72), P(100, 82), P(82, 88), P(62, 91)],
          tone: 'accent'),
      Seg('flow', P(90, 86), P(80, 88), tone: 'accent', arrow: true),
    ]);
  }

  final captions = <String>[
    'Heat from the sun turns water at the surface of the sea into water vapour.',
    'The vapour rises, cools, and condenses into droplets that form clouds.',
    'The droplets join and fall as rain over the mountains.',
    'Rain runs down rivers and flows back into the sea.',
  ];

  return Scene(
    caption: captions[s],
    parts: [Sketch(shapes)],
  );
}