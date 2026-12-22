import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Doppler effect',
  steps: ['Siren at rest', 'Waves bunch up ahead', 'Waves spread out behind'],
  inputs: [Input('speed', 'Ambulance speed', 0.3, min: 0.05, max: 0.8)],
  look: 'sky',
);

Scene frame(Frame f) {
  final v = f.number('speed');
  const gap = 6.0; // distance the wave front travels between crests
  const n = 5; // number of crests emitted so far
  final ax = 40 + v * gap * n; // where the ambulance is now
  final rings = <Circle>[];
  for (var k = 0; k <= n; k++) {
    final cx = 40 + v * gap * k; // where the ambulance was when crest k left
    final r = gap * (n - k) + 2.0; // how far that crest has spread
    rings.add(Circle('w$k', P(cx, 50), r));
  }
  final caption = [
    'A siren sends out crests of sound at regular intervals.',
    'The ambulance moves toward the listener, so the crests in front are squeezed together.',
    'Behind the ambulance the crests are stretched apart, so the pitch drops.',
  ][f.step];
  return Scene(
    caption: caption,
    parts: [
      Sketch([
        for (final r in rings) r,
        Rect('car', P(ax - 6, 46), 12, 6),
        Label('carl', P(ax, 40), 'Ambulance'),
        Circle('head', P(132, 40), 3),
        Rect('body', P(129, 44), 6, 10),
        Label('listen', P(132, 60), 'Listener'),
      ]),
    ],
    values: [
      Value('Speed', '${(v * 100).round()}% of sound'),
      Value('Ahead', f.step == 1 ? 'higher pitch' : 'normal'),
      Value('Behind', f.step == 2 ? 'lower pitch' : 'normal'),
    ],
  );
}