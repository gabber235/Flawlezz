import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Pitch and frequency',
  steps: ['A at 440 Hz', 'An octave up: 880 Hz', 'Compare the waves', 'Try your own frequency'],
  inputs: [Input('freq', 'Frequency of upper fork', 880, min: 220, max: 880, unit: 'Hz')],
  look: 'lab',
);

Scene frame(Frame f) {
  final low = 440.0;
  final high = f.step == 3 ? f.number('freq') : 880.0;
  double pitchOf(double hz) => (hz - 220) / 660;

  final lowSpots = [
    [Spot('waves', label: '440 Hz', tone: 'accent')],
    <Spot>[],
    [Spot('waves', label: 'Slower, wider rings')],
    <Spot>[],
  ][f.step];
  final highSpots = [
    <Spot>[],
    [Spot('waves', label: '880 Hz', tone: 'accent')],
    [Spot('waves', label: 'Tighter rings')],
    [Spot('waves', label: 'Higher frequency', tone: 'accent')],
  ][f.step];

  return Scene(
    caption: [
      'The note A is a steady 440 vibrations per second.',
      'An octave higher is double the frequency: 880 vibrations per second, the same note name.',
      'Both forks send out sound. The higher one packs its rings closer, so its wavelength is half as long.',
      'Drag the frequency of the upper fork: the higher it goes, the closer the rings sit.',
    ][f.step],
    parts: [
      Diagram(
        things: [
          Subject('lo', 'tuning-fork', label: 'A 440 Hz', at: P(0, 0.6), size: 2.6,
              tone: f.step == 0 || f.step == 2 ? 'accent' : 'main',
              spots: lowSpots, params: [Param('pitch', pitchOf(low)), Param('loudness', 0.5)]),
          Subject('hi', 'tuning-fork', label: 'Higher note', at: P(4.2, 0.6), size: 2.6,
              tone: f.step >= 1 ? 'accent' : 'muted',
              spots: highSpots, params: [Param('pitch', pitchOf(high)), Param('loudness', 0.5)]),
        ],
      ),
    ],
    values: [
      Value('Low note', low.round(), unit: 'Hz'),
      Value('High note', high.round(), unit: 'Hz'),
      Value('Wavelength high', (34300 / high).round() / 100, unit: 'm'),
    ],
  );
}