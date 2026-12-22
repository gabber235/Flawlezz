import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Pitch and frequency',
  steps: ['A at 440 Hz', 'An octave up'],
  inputs: [Input('freq', 'Frequency', 880, min: 220, max: 1000, unit: 'Hz')],
  look: 'stars',
);

double pitchFor(double hz) => ((hz - 220) / 780).clamp(0.0, 1.0);

Scene frame(Frame f) {
  final hz = f.step == 0 ? 440.0 : f.number('freq');
  final wavelength = (343 / hz * 100).round() / 100;
  return Scene(
    caption: f.step == 0
        ? 'The note A vibrates 440 times a second. Its sound waves spread in wide rings because each wave is long.'
        : 'The right fork vibrates ${hz.round()} times a second. Doubling the frequency to 880 Hz gives the octave above, with waves half as long.',
    parts: [
      Diagram(things: [
        Subject(
          'lo',
          'tuning-fork',
          at: f.step == 0 ? P(2, 2) : P(1, 2),
          size: f.step == 0 ? 3 : 2.6,
          label: 'A 440 Hz',
          tone: 'main',
          params: [Param('pitch', pitchFor(440))],
          spots: [Spot('waves', label: 'Sound waves')],
        ),
        if (f.step == 1)
          Subject(
            'hi',
            'tuning-fork',
            at: P(3.4, 2),
            size: 2.6,
            label: '${hz.round()} Hz',
            tone: 'accent',
            params: [Param('pitch', pitchFor(hz))],
            spots: [Spot('waves', label: 'Sound waves', tone: 'accent')],
          ),
      ]),
    ],
    values: [
      Value('Frequency', hz, unit: 'Hz'),
      Value('Wavelength', wavelength, unit: 'm'),
    ],
  );
}