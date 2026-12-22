import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The Doppler effect',
  steps: ['Ambulance approaching', 'Passing the listener', 'Moving away'],
  inputs: [Input('speed', 'Ambulance speed', 30, min: 0, max: 60, unit: 'm/s')],
  look: 'sky',
);

Scene frame(Frame f) {
  const sound = 343.0;
  const emitted = 440.0;
  final v = f.number('speed');
  final heard = [
    emitted * sound / (sound - v),
    emitted,
    emitted * sound / (sound + v),
  ][f.step];
  final sirenX = [0.5, 3.0, 5.5][f.step];
  final pitch = (((heard - 300) / 300).clamp(0.0, 1.0)).toDouble();
  String hi(int i) => f.step == i ? 'accent' : 'main';

  return Scene(
    caption: [
      'As the ambulance comes closer, its waves bunch up and the pitch sounds higher.',
      'Beside the listener, the pitch is the true 440 Hz.',
      'As it moves away, the waves stretch out and the pitch sounds lower.',
    ][f.step],
    parts: [
      Diagram(
        things: [
          Subject(
            'siren',
            'tuning-fork',
            at: P(sirenX, 0),
            size: 2.4,
            tone: 'accent',
            label: 'Siren',
            spots: [Spot('waves', label: 'Wave crests')],
            params: [Param('pitch', pitch), Param('loudness', 0.6)],
          ),
          Prop('listener', 'person', label: 'Listener', at: P(3, 3), size: 1.2, tone: hi(1)),
        ],
        links: [Link('siren', 'listener', label: 'sound', style: 'dashed')],
      ),
    ],
    values: [
      Value('Heard', heard.round(), unit: 'Hz'),
      Value('Emitted', 440, unit: 'Hz'),
      Value('Speed', v, unit: 'm/s'),
    ],
  );
}