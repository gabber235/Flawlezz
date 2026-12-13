import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The French Revolution, 1789 to 1799',
  steps: ['Storming the Bastille', 'Declaration of Rights', 'End of the monarchy', 'The Terror', 'Napoleon takes power'],
  look: 'map',
);

Scene frame(Frame f) {
  final s = f.step;
  String hi(int i) => s == i ? 'accent' : 'muted';
  final years = [1789.5, 1789.6, 1792.7, 1793.5, 1799.9];
  return Scene(
    caption: [
      'On 14 July 1789 Parisians stormed the Bastille, a royal fortress and prison.',
      'In August 1789 the National Assembly adopted the Declaration of the Rights of Man and of the Citizen.',
      'In September 1792 the monarchy was abolished and France became a republic.',
      'From 1793 to 1794 the Committee of Public Safety ruled through the Terror, and thousands were executed.',
      'In November 1799 Napoleon Bonaparte seized power in a coup, ending the Directory and the republican phase.',
    ][s],
    parts: [
      Diagram(things: [
        if (s == 0) Prop('bastille', 'castle', label: 'Bastille', at: P(2, 2), size: 2.8, tone: 'accent'),
        if (s == 1) Prop('rights', 'scroll', label: 'Declaration', at: P(2, 2), size: 2.8, tone: 'accent'),
        if (s == 2) Prop('republic', 'flag', label: 'Republic', at: P(2, 2), size: 2.8, tone: 'accent'),
        if (s == 3) Prop('terror', 'flame', label: 'Terror', at: P(2, 2), size: 2.8, tone: 'accent'),
        if (s == 4) Prop('napoleon', 'person', label: 'Napoleon', at: P(2, 2), size: 2.8, tone: 'accent'),
      ]),
      Timeline(
        from: 1789,
        to: 1799,
        now: years[s],
        spans: [Span('rev', 1789, 1799, 'Revolution')],
        events: [
          Event('e0', 1789.5, 'Bastille', tone: hi(0)),
          Event('e1', 1789.6, 'Rights', tone: hi(1)),
          Event('e2', 1792.7, 'Republic', tone: hi(2)),
          Event('e3', 1793.5, 'Terror', tone: hi(3)),
          Event('e4', 1799.9, 'Napoleon', tone: hi(4)),
        ],
      ),
    ],
    values: [Value('Year', ['1789', '1789', '1792', '1793–94', '1799'][s])],
  );
}