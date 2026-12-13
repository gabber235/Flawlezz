import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Doppler effect',
  steps: ['Approaching', 'Passing', 'Receding'],
  inputs: [Input('speed', 'Siren speed', 30, min: 0, max: 80, unit: 'm/s')],
  look: 'city',
);

Scene frame(Frame f) {
  const sound = 343.0;
  const siren = 700.0;
  final vs = f.number('speed');
  final approach = f.step == 0;
  final recede = f.step == 2;

  // Ratio of heard to true frequency: squeezed waves ahead, stretched behind.
  final r = f.step == 1
      ? 1.0
      : approach
          ? sound / (sound - vs)
          : sound / (sound + vs);
  final heard = siren * r;
  final pitch = (0.5 + (r - 1) * 1.5).clamp(0.0, 1.0).toDouble();
  final x = [0.5, 3.0, 5.5][f.step];

  return Scene(
    caption: [
      'Waves bunch up in front of the siren, so the sound arrives at a higher pitch.',
      'As it passes, the heard pitch matches the true pitch.',
      'Waves stretch out behind it, so the pitch drops as it moves away.',
    ][f.step],
    parts: [
      Diagram(
        things: [
          Subject(
            'siren',
            'tuning-fork',
            at: P(x, 1.6),
            size: 2.5,
            label: 'Siren',
            tone: approach || recede ? 'accent' : 'main',
            spots: <Spot>[
              if (f.step != 1)
                Spot('waves', label: approach ? 'Crowded ahead' : 'Stretched behind'),
            ],
            params: [Param('pitch', pitch), Param('loudness', 0.6)],
          ),
          Prop('ear', 'person', label: 'Listener', at: P(3, 4.2), size: 1.4),
        ],
        links: [Link('siren', 'ear', label: 'sound', style: 'dashed')],
      ),
    ],
    values: [
      Value('True pitch', 700, unit: 'Hz'),
      Value('Heard', heard.round(), unit: 'Hz'),
      Value('Pitch', approach ? 'higher' : recede ? 'lower' : 'same'),
    ],
  );
}