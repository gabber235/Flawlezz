import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The French Revolution, 1789 to 1799',
  steps: ['The Bastille', 'Rights declared', 'Monarchy ends', 'The Terror', 'Napoleon rises'],
  look: 'city',
);

Scene frame(Frame f) {
  final s = f.step;
  String hi(int i) => s == i ? 'accent' : 'main';

  final kinds = ['castle', 'scroll', 'flag', 'person', 'star'];
  final labels = ['Bastille', 'Declaration', 'Republic', 'Terror', 'Napoleon'];
  final years = ['1789', '1789', '1792', '1793 to 1794', '1799'];
  final nowYear = [1789, 1789, 1792, 1793, 1799];
  final caps = [
    'On 14 July 1789, Parisians stormed the Bastille, a royal prison and symbol of royal power.',
    'In August 1789 the National Assembly declared the Rights of Man and of the Citizen.',
    'In 1792 the monarchy was abolished and France became a republic.',
    'From 1793 to 1794 the Committee of Public Safety ruled through the Terror, with mass executions.',
    'In 1799 Napoleon Bonaparte seized power in a coup, ending the revolutionary period.',
  ];

  return Scene(
    caption: caps[s],
    parts: [
      Diagram(things: [
        Prop('hero', kinds[s], label: labels[s], at: P(2, 1), size: 2.5, tone: 'accent'),
      ]),
      Timeline(
        from: 1789,
        to: 1800,
        now: nowYear[s],
        spans: [Span('rev', 1789, 1799, 'Revolution')],
        events: [
          Event('e0', 1789.5, 'Bastille', tone: hi(0)),
          Event('e1', 1789.7, 'Rights', tone: hi(1)),
          Event('e2', 1792.7, 'Republic', tone: hi(2)),
          Event('e3', 1793.5, 'Terror', tone: hi(3)),
          Event('e4', 1799.9, 'Napoleon', tone: hi(4)),
        ],
      ),
    ],
    values: [Value('Year', years[s])],
  );
}