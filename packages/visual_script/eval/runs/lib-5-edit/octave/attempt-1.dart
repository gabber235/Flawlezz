import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Pitch and frequency',
  steps: ['A at 440 Hz', 'A an octave up: 880 Hz', 'Your frequency'],
  inputs: [Input('freq', 'Frequency', 440, min: 220, max: 880, unit: 'Hz')],
  look: 'lab',
);

Scene frame(Frame f) {
  final hz = [440.0, 880.0, f.number('freq')][f.step];
  final pitch = (hz - 220) / 660;
  final loud = 0.6;
  final spots = <Spot>[
    Spot('prong', label: 'Prongs', tone: 'accent'),
    Spot('waves', label: f.step == 1 ? 'Closer rings' : 'Pressure waves', tone: 'accent'),
  ];
  return Scene(
    caption: [
      'The note A at 440 Hz: the prongs swing 440 times a second and send out waves at that rate.',
      'An octave up is A at 880 Hz: twice the frequency, so the rings come twice as often and sit closer together.',
      'Drag the frequency to hear how the rings tighten as the pitch rises. Wavelength is the speed of sound divided by the frequency.',
    ][f.step],
    parts: [
      Diagram(
        things: [
          Subject('t', 'tuning-fork', at: P(0, 0), size: 3.2, tone: 'main', spots: spots,
              params: [Param('pitch', pitch), Param('loudness', loud)]),
          Prop('ear', 'person', label: 'Listener', at: P(4, 0.6), size: 1.1,
              tone: 'accent'),
        ],
        links: [Link('t.out', 'ear', label: 'sound', style: 'dashed')],
      ),
    ],
    values: [
      Value('Frequency', hz.round(), unit: 'Hz'),
      Value('Wavelength', (34300 / hz).round() / 100, unit: 'm'),
      if (f.step == 1) Value('Ratio to A 440', 2),
    ],
  );
}