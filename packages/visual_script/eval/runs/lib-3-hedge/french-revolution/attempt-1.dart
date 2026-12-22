import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The French Revolution, 1789 to 1799',
  steps: [
    'Storming the Bastille',
    'Declaration of Rights',
    'End of the monarchy',
    'The Terror',
    'Napoleon takes power',
  ],
  look: 'map',
);

Scene frame(Frame f) {
  const years = [1789.5, 1789.7, 1792.7, 1793.6, 1799.9];
  const dates = ['14 July 1789', '26 August 1789', 'September 1792', '1793 to 1794', 'November 1799'];
  String hi(int i) => f.step == i ? 'accent' : 'main';

  final kinds = ['castle', 'scroll', 'flag', 'flag', 'star'];
  final labels = ['Bastille', 'Rights of Man', 'Republic', 'Terror', 'Napoleon'];

  final events = <Event>[
    Event('e0', 1789.5, 'Bastille', tone: hi(0)),
    Event('e1', 1789.7, 'Rights', tone: hi(1)),
    Event('e2', 1792.7, 'Republic', tone: hi(2)),
    Event('e3', 1799.9, 'Napoleon', tone: hi(4)),
  ];

  return Scene(
    caption: [
      'On 14 July 1789, Parisians stormed the Bastille, a royal fortress and prison that symbolised royal authority.',
      'In August 1789 the National Assembly adopted the Declaration of the Rights of Man and of the Citizen.',
      'In September 1792 the monarchy was abolished and France was declared a republic.',
      'From 1793 to 1794 the Committee of Public Safety ruled through the Terror, executing thousands of suspected enemies.',
      'In November 1799 Napoleon Bonaparte seized power in the coup of 18 Brumaire and ended the revolutionary government.',
    ][f.step],
    parts: [
      Diagram(things: [
        Prop('hero', kinds[f.step], label: labels[f.step], at: P(2, 1.5), size: 2.5, tone: 'accent'),
      ]),
      Timeline(
        from: 1789,
        to: 1800,
        events: events,
        spans: [Span('terror', 1793.5, 1794.5, 'Terror')],
        now: years[f.step],
      ),
    ],
    values: [Value('Date', dates[f.step])],
  );
}