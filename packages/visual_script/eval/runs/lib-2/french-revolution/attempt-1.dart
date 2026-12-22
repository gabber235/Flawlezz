import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The French Revolution, 1789 to 1799',
  steps: ['Bastille', 'Rights of Man', 'Monarchy ends', 'The Terror', 'Napoleon'],
  look: 'city',
);

Scene frame(Frame f) {
  final s = f.step;
  String hi(int i) => s == i ? 'accent' : 'main';
  double sz(int i) => s == i ? 2.8 : 1.2;
  final years = [1789, 1789, 1792, 1793, 1799];
  final captions = [
    'On 14 July 1789, Parisians stormed the Bastille, a royal fortress and prison, and the crown lost control of the capital.',
    'In August 1789 the National Assembly adopted the Declaration of the Rights of Man and of the Citizen.',
    'In September 1792 the monarchy was abolished and France was declared a republic.',
    'From 1793 to 1794 the Committee of Public Safety ruled through the Terror, and thousands were executed.',
    'In November 1799 Napoleon Bonaparte seized power in a coup, ending the Directory and the Revolution.',
  ];

  return Scene(
    caption: captions[s],
    parts: [
      Diagram(things: [
        Prop('bastille', 'castle', label: 'Bastille', at: P(1, 1.5), size: sz(0), tone: hi(0)),
        Prop('rights', 'scroll', label: 'Rights of Man', at: P(3.6, 0.8), size: sz(1), tone: hi(1)),
        Prop('republic', 'flag', label: 'Republic', at: P(3.6, 3.0), size: sz(2), tone: hi(2)),
        Prop('terror', 'person', label: 'Robespierre', at: P(1, 3.8), size: sz(3), tone: hi(3)),
        Prop('napoleon', 'star', label: 'Napoleon', at: P(6.2, 2.0), size: sz(4), tone: hi(4)),
      ]),
      Timeline(
        from: 1789,
        to: 1800,
        events: [
          Event('e0', 1789.5, 'Bastille', tone: hi(0)),
          Event('e1', 1789.7, 'Rights', tone: hi(1)),
          Event('e2', 1792.7, 'Republic', tone: hi(2)),
          Event('e3', 1793.5, 'Terror', tone: hi(3)),
          Event('e4', 1799.9, 'Napoleon', tone: hi(4)),
        ],
        spans: [Span('rev', 1789, 1799, 'Revolution')],
        now: years[s],
      ),
    ],
    values: [Value('Year', years[s])],
  );
}