import 'dart:math';

import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Pitch and frequency',
  steps: ['A at 440 Hz', 'An octave up: 880 Hz', 'Your own note'],
  inputs: [Input('freq', 'Frequency', 440, min: 220, max: 880, unit: ' Hz')],
  look: 'stars',
);

double pitchOf(double hz) => log(hz / 220) / log(2) / 2;

Scene frame(Frame f) {
  final learner = f.integer('freq').toDouble();
  final hz = f.step == 0 ? 440.0 : f.step == 1 ? 880.0 : learner;
  final caption = [
    'The note A is 440 vibrations per second, so its frequency is 440 Hz.',
    'One octave up doubles the frequency to 880 Hz. The waves are half as long.',
    'Drag the frequency to hear how a higher frequency gives a higher pitch.',
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      Diagram(things: [
        Subject(
          'a',
          'tuning-fork',
          label: 'A 440 Hz',
          at: P(0, 0),
          size: 2.5,
          tone: f.step == 0 ? 'accent' : 'main',
          spots: [Spot('prong', label: 'Prongs', tone: 'accent')],
          params: [Param('pitch', pitchOf(440)), Param('loudness', 0.6)],
        ),
        if (f.step >= 1)
          Subject(
            'b',
            'tuning-fork',
            label: f.step == 1 ? 'A 880 Hz' : 'Your note',
            at: P(4, 0),
            size: 2.5,
            tone: 'accent',
            params: [Param('pitch', pitchOf(hz)), Param('loudness', 0.6)],
          ),
      ]),
    ],
    values: [
      Value('Frequency', '${hz.round()} Hz'),
      Value('Wavelength', '${(343 / hz).toStringAsFixed(2)} m'),
    ],
  );
}