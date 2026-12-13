import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'An epidemic over 100 days',
  steps: ['Start', 'Spreading', 'Peak', 'Over'],
  inputs: [Input('beta', 'Infection rate', 0.3, min: 0.1, max: 0.6)],
  look: 'city',
);

// SIR model with a fixed recovery rate, population 1000, one-day steps.
List<List<double>> simulate(double beta) {
  const gamma = 0.1;
  const n = 1000.0;
  var s = 990.0, i = 10.0, r = 0.0;
  final out = <List<double>>[];
  for (var d = 0; d <= 100; d++) {
    out.add([s, i, r]);
    final newInfections = beta * s * i / n;
    final newRecoveries = gamma * i;
    s -= newInfections;
    i += newInfections - newRecoveries;
    r += newRecoveries;
  }
  return out;
}

Scene frame(Frame f) {
  final data = simulate(f.number('beta'));
  var peakDay = 0;
  for (var d = 0; d <= 100; d++) {
    if (data[d][1] > data[peakDay][1]) peakDay = d;
  }
  final day = [0, 33, 66, 100][f.step];
  // Lines need at least two points, so the drawn span is never shorter than one day.
  final last = day < 1 ? 1 : day;

  List<P> path(int k) => [for (var d = 0; d <= last; d++) P(d.toDouble(), data[d][k])];

  return Scene(
    caption: [
      'Most people are susceptible at the start; a few are already infected.',
      'Infections grow as each infected person meets susceptible people.',
      'Infections peak when the most people are infected at once.',
      'Later, most people have recovered and the infection dies out.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('Day', 0, 100, unit: 'd'),
        y: Axis('People', 0, 1000),
        lines: [
          Line('s', path(0), label: 'Susceptible', tone: 'other'),
          Line('i', path(1), label: 'Infected', tone: 'bad'),
          Line('r', path(2), label: 'Recovered', tone: 'good'),
        ],
        dots: [
          Dot('now', P(day.toDouble(), data[day][1]), label: 'Today', tone: 'accent'),
          Dot('peak', P(peakDay.toDouble(), data[peakDay][1]), label: 'Peak', tone: 'main'),
        ],
      ),
    ],
    values: [
      Value('Peak day', peakDay),
      Value('Peak infected', data[peakDay][1].round()),
      Value('Infected today', data[day][1].round()),
    ],
  );
}