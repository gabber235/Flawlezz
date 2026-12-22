import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The Doppler effect',
  steps: ['Approaching', 'Passing', 'Receding'],
  inputs: [Input('speed', 'Ambulance speed', 30, min: 0, max: 60, unit: 'm/s')],
  look: 'sky',
);

double clamp01(double x) => x < 0 ? 0 : (x > 1 ? 1 : x);

Scene frame(Frame f) {
  const sound = 343.0;
  const emitted = 700.0;
  final v = f.number('speed');
  // Approaching: waves bunch up, so the heard frequency rises.
  // Passing: the heard frequency equals the emitted frequency.
  // Receding: waves stretch out, so the heard frequency falls.
  final heard = [
    emitted * sound / (sound - v),
    emitted,
    emitted * sound / (sound + v),
  ][f.step];
  final pitch = clamp01((heard - 400) / 600);
  final x = [1.2, 3.6, 6.0][f.step];
  final caption = [
    'Waves ahead of the siren are squeezed together, so the pitch sounds higher.',
    'As it passes the listener, the heard pitch equals the true pitch.',
    'Waves behind the siren are stretched out, so the pitch sounds lower.',
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      Diagram(things: [
        Subject(
          'siren',
          'tuning-fork',
          at: P(x, 1.4),
          size: 2.4,
          tone: 'accent',
          spots: [Spot('prong', label: 'Siren')],
          params: [Param('pitch', pitch), Param('loudness', 0.6)],
        ),
        Prop('car', 'car', label: 'Ambulance', at: P(x, 3.0), size: 1.2, tone: 'accent'),
        Prop('listener', 'person', label: 'Listener', at: P(3.6, 4.4), size: 1.1),
      ]),
    ],
    values: [
      Value('Emitted', emitted, unit: 'Hz'),
      Value('Heard', heard.roundToDouble(), unit: 'Hz'),
    ],
  );
}