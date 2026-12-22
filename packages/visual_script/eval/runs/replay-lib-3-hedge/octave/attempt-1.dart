import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Pitch and frequency',
  steps: ['A at 440 Hz', 'An octave up: 880 Hz', 'Change the frequency'],
  inputs: [Input('freq', 'Frequency', 440, min: 110, max: 880, unit: 'Hz')],
  look: 'stars',
);

Scene frame(Frame f) {
  final hz = f.step == 2 ? f.number('freq') : 440.0;
  final pitch = (hz - 110) / 770; // 0 = low (wide rings), 1 = high (tight rings)
  final wavelength = 343 / hz; // metres, speed of sound about 343 m/s
  final heroTone = f.step == 1 ? 'muted' : 'accent';
  final octTone = f.step == 1 ? 'accent' : 'muted';

  return Scene(
    caption: [
      'A at 440 Hz: the fork vibrates 440 times a second, and its sound waves are 0.78 m long.',
      'Doubling the frequency to 880 Hz gives the octave above. Its waves are half as long.',
      'Drag the slider: a higher frequency means a higher pitch and shorter waves.',
    ][f.step],
    parts: [
      Diagram(things: [
        Subject('hero', 'tuning-fork', at: P(1.5, 1), size: 3, label: '${hz.round()} Hz', tone: heroTone, spots: [Spot('prong', label: 'Prongs')], params: [Param('pitch', pitch), Param('loudness', 0.6)]),
        if (f.step >= 1)
          Subject('oct', 'tuning-fork', at: P(6, 1.5), size: 2, label: 'A 880 Hz', tone: octTone, spots: [Spot('prong', label: 'Prongs')], params: [Param('pitch', 1.0), Param('loudness', 0.6)]),
      ]),
    ],
    values: [
      Value('Frequency', '${hz.round()} Hz'),
      Value('Wavelength', '${wavelength.toStringAsFixed(2)} m'),
    ],
  );
}