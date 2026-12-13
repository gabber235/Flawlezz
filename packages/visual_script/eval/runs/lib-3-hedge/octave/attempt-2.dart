import 'dart:math';
import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Pitch and frequency',
  steps: ['A at 440 Hz', 'An octave up: 880 Hz', 'Change the frequency'],
  inputs: [Input('freq', 'Frequency of the low fork', 440, min: 220, max: 880, unit: 'Hz')],
  look: 'stars',
);

// Pitch param: 0 at 220 Hz, 1 at 1760 Hz, on a log scale so each octave is equal.
double pitchOf(double hz) => (log(hz / 220) / ln2 / 3).clamp(0.0, 1.0).toDouble();

// Speed of sound in air is about 343 m/s, so wavelength = 343 / frequency.
double wavelengthOf(double hz) => (343 / hz * 100).round() / 100;

Scene frame(Frame f) {
  final a = f.step == 2 ? f.number('freq') : 440.0;
  final b = a * 2;
  final captions = [
    'A tuning fork at 440 Hz vibrates 440 times a second, so its sound waves are spaced far apart.',
    'Doubling the frequency to 880 Hz gives the octave. The wavelength halves and the rings sit closer.',
    'The higher the frequency, the shorter the wavelength and the higher the pitch.',
  ];
  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(things: [
        Subject(
          'low', 'tuning-fork', at: P(0, 0), size: 3,
          label: '${a.round()} Hz',
          tone: f.step == 1 ? 'muted' : 'accent',
          spots: [Spot('waves', label: 'Sound waves')],
          params: [Param('pitch', pitchOf(a)), Param('loudness', 0.6)],
        ),
        Subject(
          'high', 'tuning-fork', at: P(5, 0), size: 3,
          label: '${b.round()} Hz',
          tone: f.step == 1 ? 'accent' : 'muted',
          spots: [Spot('waves', label: 'Sound waves')],
          params: [Param('pitch', pitchOf(b)), Param('loudness', 0.6)],
        ),
      ]),
    ],
    values: [
      Value('Low frequency', a.round(), unit: 'Hz'),
      Value('Low wavelength', wavelengthOf(a), unit: 'm'),
      Value('High frequency', b.round(), unit: 'Hz'),
      Value('High wavelength', wavelengthOf(b), unit: 'm'),
    ],
  );
}