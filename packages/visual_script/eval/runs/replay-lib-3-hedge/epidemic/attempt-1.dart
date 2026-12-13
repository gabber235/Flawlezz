import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'An epidemic over 100 days',
  steps: ['Start', 'Spread', 'Peak', 'Burn out'],
  inputs: [Input('beta', 'Infection rate', 0.3, min: 0.1, max: 0.6, unit: '/day')],
  look: 'city',
);

const population = 1000.0;
const recovery = 0.1;

// Returns [susceptible, infected, recovered], one value per day from 0 to 100.
List<List<double>> simulate(double beta) {
  final s = <double>[], i = <double>[], r = <double>[];
  var sv = population - 10, iv = 10.0, rv = 0.0;
  const sub = 10;
  for (var d = 0; d <= 100; d++) {
    s.add(sv);
    i.add(iv);
    r.add(rv);
    for (var k = 0; k < sub; k++) {
      final dt = 1.0 / sub;
      final newInf = beta * sv * iv / population * dt;
      final newRec = recovery * iv * dt;
      sv -= newInf;
      iv += newInf - newRec;
      rv += newRec;
    }
  }
  return [s, i, r];
}

int peakOf(List<double> infected) {
  var best = 0;
  for (var d = 1; d <= 100; d++) {
    if (infected[d] > infected[best]) best = d;
  }
  return best;
}

List<P> curve(List<double> v) => [for (var d = 0; d <= 100; d++) P(d.toDouble(), v[d])];

Scene frame(Frame f) {
  final run = simulate(f.number('beta'));
  final s = run[0], i = run[1], r = run[2];
  final peak = peakOf(i);
  final day = [0, 25, peak, 100][f.step];
  return Scene(
    caption: [
      'Almost everyone is susceptible, and only a few people start out infected.',
      'Each infected person passes the infection on, so the infected group grows.',
      'Infections peak when the most people are infected at once, then fall as recoveries catch up.',
      'By day 100 most people have recovered and few remain susceptible.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('Day', 0, 100, unit: 'days'),
        y: Axis('People', 0, 1000),
        lines: [
          Line('s', curve(s), label: 'Susceptible', tone: 'main'),
          Line('i', curve(i), label: 'Infected', tone: 'bad'),
          Line('r', curve(r), label: 'Recovered', tone: 'good'),
        ],
        dots: [
          Dot('now', P(day.toDouble(), i[day]), label: 'Day $day', tone: 'accent'),
          Dot('peak', P(peak.toDouble(), i[peak]), label: 'Peak', tone: 'bad'),
        ],
      ),
    ],
    values: [
      Value('Day', day),
      Value('Infected now', i[day].round()),
      Value('Peak day', peak),
      Value('Peak infected', i[peak].round()),
    ],
  );
}