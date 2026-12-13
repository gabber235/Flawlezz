import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The French Revolution, 1789 to 1799',
  steps: ['The Bastille falls', 'Rights declared', 'Monarchy ends', 'The Terror', 'Napoleon takes power'],
  look: 'city',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'muted';
  double big(int i) => f.step == i ? 2.4 : 1.2;
  final years = <double>[1789.5, 1789.6, 1792.7, 1794.0, 1799.9];
  final captions = [
    'Crowds storm the Bastille fortress in Paris on 14 July 1789.',
    'The National Assembly adopts the Declaration of the Rights of Man and of the Citizen.',
    'The king is suspended in 1792 and France is declared a republic.',
    'The Committee of Public Safety rules through the Terror, and executions rise sharply.',
    'In November 1799 Napoleon Bonaparte seizes power in the coup of 18 Brumaire.',
  ];
  final yearLabels = ['1789', '1789', '1792', '1793 to 1794', '1799'];

  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(things: [
        Prop('castle', 'castle', label: 'Bastille', at: P(1, 1), size: big(0), tone: hi(0)),
        Prop('scroll', 'scroll', label: 'Rights', at: P(3, 1), size: big(1), tone: hi(1)),
        Prop('flag', 'flag', label: 'Republic', at: P(5, 1), size: big(2), tone: hi(2)),
        Prop('document', 'document', label: 'Suspects law', at: P(7, 1), size: big(3), tone: hi(3)),
        Prop('cannon', 'cannon', label: 'Napoleon', at: P(9, 1), size: big(4), tone: hi(4)),
      ]),
      Timeline(
        from: 1789,
        to: 1800,
        now: years[f.step],
        events: [
          Event('bastille', 1789.5, 'Bastille', tone: hi(0)),
          Event('rights', 1789.6, 'Rights', tone: hi(1)),
          Event('monarchy', 1792.7, 'Monarchy ends', tone: hi(2)),
          Event('napoleon', 1799.9, 'Napoleon', tone: hi(4)),
        ],
        spans: [
          Span('terror', 1793.5, 1794.5, 'Terror'),
        ],
      ),
    ],
    values: [Value('Year', yearLabels[f.step])],
  );
}