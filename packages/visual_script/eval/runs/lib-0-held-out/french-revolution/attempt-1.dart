import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The French Revolution, 1789–1799',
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
  const kinds = ['castle', 'scroll', 'flag', 'gear', 'star'];
  const labels = ['Bastille', 'Rights of Man', 'Republic', 'Terror', 'Napoleon'];
  const dates = ['14 July 1789', 'August 1789', 'September 1792', '1793–1794', '9 November 1799'];
  const years = [1789.5, 1789.6, 1792.7, 1793.5, 1799.9];

  return Scene(
    caption: [
      'On 14 July 1789, Parisians stormed the Bastille, a royal fortress and prison.',
      'In August 1789 the National Assembly adopted the Declaration of the Rights of Man and of the Citizen.',
      'In 1792 the monarchy was abolished and France became a republic; Louis XVI was executed in January 1793.',
      'From 1793 to 1794 the Committee of Public Safety ruled through the Terror, and thousands were executed.',
      'On 9 November 1799 Napoleon Bonaparte seized power in a coup, ending the revolutionary period.',
    ][f.step],
    parts: [
      Diagram(things: [
        Prop('hero', kinds[f.step], label: labels[f.step], at: P(2, 1), size: 2.5, tone: 'accent'),
      ]),
      Timeline(
        from: 1789,
        to: 1800,
        events: [
          Event('bastille', 1789.5, 'Bastille', tone: hi(0)),
          Event('rights', 1789.6, 'Rights', tone: hi(1)),
          Event('republic', 1792.7, 'Republic', tone: hi(2)),
          Event('terror', 1793.5, 'Terror', tone: hi(3)),
          Event('napoleon', 1799.9, 'Napoleon', tone: hi(4)),
        ],
        spans: [
          Span('constituent', 1789, 1792, 'Constituent'),
          Span('convention', 1792, 1795, 'Convention'),
          Span('directory', 1795, 1799, 'Directory'),
        ],
        now: years[f.step],
      ),
    ],
    values: [Value('Date', dates[f.step])],
  );
}