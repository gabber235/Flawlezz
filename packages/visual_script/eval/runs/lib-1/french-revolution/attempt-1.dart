import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The French Revolution, 1789 to 1799',
  steps: ['Bastille', 'Rights of Man', 'Monarchy ends', 'The Terror', 'Napoleon'],
  look: 'map',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'muted';
  final captions = [
    'In July 1789 Parisian crowds storm the Bastille, a royal fortress and prison.',
    'In August 1789 the National Assembly adopts the Declaration of the Rights of Man and of the Citizen.',
    'In September 1792 the monarchy is abolished and France is declared a republic.',
    'From 1793 to 1794 the Committee of Public Safety rules through the Terror, and thousands are executed.',
    'In 1799 Napoleon Bonaparte seizes power in a coup, ending the revolutionary government.',
  ];
  final years = [1789.5, 1789.6, 1792.7, 1793.5, 1799.9];
  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(things: [
        Prop('bastille', 'castle', label: 'Bastille', at: P(2, 2), size: 2.4, tone: hi(0)),
        Prop('cannon', 'cannon', label: 'Cannon', at: P(3.6, 3.4), size: 1, tone: hi(0)),
        Prop('rights', 'scroll', label: 'Rights of Man', at: P(6, 1.6), size: 1.6, tone: hi(1)),
        Prop('republic', 'flag', label: 'Republic', at: P(6, 3.8), size: 1.6, tone: hi(2)),
        Node('terror', 'Terror', sub: '1793-94', shape: 'round', at: P(2, 4.8), tone: hi(3)),
        Prop('napoleon', 'person', label: 'Napoleon', at: P(8.4, 2.6), size: 1.8, tone: hi(4)),
      ]),
      Timeline(
        from: 1789,
        to: 1800,
        events: [
          Event('bast', 1789.5, 'Bastille', tone: f.step == 0 ? 'accent' : 'muted'),
          Event('rep', 1792.7, 'Republic', tone: f.step == 2 ? 'accent' : 'muted'),
          Event('nap', 1799.9, 'Napoleon', tone: f.step == 4 ? 'accent' : 'muted'),
        ],
        spans: [Span('terror', 1793, 1794.5, 'Terror')],
        now: years[f.step],
      ),
    ],
    values: [
      Value('Year', ['1789', '1789', '1792', '1793-94', '1799'][f.step]),
    ],
  );
}