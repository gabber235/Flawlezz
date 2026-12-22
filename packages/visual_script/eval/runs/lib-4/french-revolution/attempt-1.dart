import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The French Revolution, 1789-1799',
  steps: [
    'Storming the Bastille',
    'Declaration of Rights',
    'End of the monarchy',
    'The Terror',
    'Napoleon takes power',
  ],
  look: 'city',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';
  final years = [1789, 1789, 1792, 1794, 1799];
  final captions = [
    'On 14 July 1789, Parisians stormed the Bastille, a royal prison and symbol of royal power.',
    'In August 1789 the National Assembly declared the rights of man and of the citizen.',
    'In 1792 the monarchy was abolished and France became a republic.',
    'From 1793 to 1794 the Committee of Public Safety ruled through the Terror, with mass executions.',
    'In 1799 Napoleon Bonaparte seized power in a coup and ended the Revolution.',
  ];
  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(things: [
        Prop('bastille', 'castle', label: 'Bastille', at: P(1.5, 2), size: 2.2, tone: hi(0)),
        Prop('decl', 'scroll', label: 'Rights of Man', at: P(4.4, 1.2), size: 1.5, tone: hi(1)),
        Prop('republic', 'flag', label: 'Republic', at: P(4.4, 3.2), size: 1.5, tone: hi(2)),
        Prop('terror', 'person', label: 'Robespierre', at: P(2, 4.4), size: 1.4, tone: hi(3)),
        Prop('nap', 'person', label: 'Napoleon', at: P(6.6, 2.2), size: 1.8, tone: hi(4)),
      ]),
      Timeline(
        from: 1789,
        to: 1800,
        events: [
          Event('e0', 1789.5, 'Bastille', tone: f.step == 0 ? 'accent' : 'muted'),
          Event('e1', 1789.7, 'Rights', tone: f.step == 1 ? 'accent' : 'muted'),
          Event('e2', 1792.7, 'Republic', tone: f.step == 2 ? 'accent' : 'muted'),
          Event('e3', 1794.4, 'Terror', tone: f.step == 3 ? 'accent' : 'muted'),
          Event('e4', 1799.9, 'Napoleon', tone: f.step == 4 ? 'accent' : 'muted'),
        ],
        spans: [Span('rev', 1789, 1799, 'Revolution')],
        now: years[f.step],
      ),
    ],
    values: [Value('Year', ['1789', '1789', '1792', '1794', '1799'][f.step])],
  );
}