import 'package:visual/visual.dart';

const gamma = 0.1;

Visual visual() => Visual(
  title: 'Epidemic over 100 days',
  steps: ['Start', 'Peak of infections', 'Day 100'],
  inputs: [Input('rate', 'Infection rate', 0.3, min: 0.05, max: 0.8)],
  look: 'studio',
);

Scene frame(Frame f) {
  final beta = f.number('rate');

  // SIR model as fractions of the population, 10 small steps per day.
  final s = <double>[], inf = <double>[], rec = <double>[];
  var sus = 0.99, ill = 0.01, healed = 0.0;
  for (var day = 0; day <= 100; day++) {
    s.add(sus);
    inf.add(ill);
    rec.add(healed);
    for (var k = 0; k < 10; k++) {
      final newInfections = beta * sus * ill;
      final newRecoveries = gamma * ill;
      sus -= newInfections / 10;
      ill += (newInfections - newRecoveries) / 10;
      healed += newRecoveries / 10;
    }
  }

  var peakDay = 0;
  for (var d = 0; d <= 100; d++) {
    if (inf[d] > inf[peakDay]) peakDay = d;
  }
  final now = [0, peakDay, 100][f.step];

  List<P> curve(List<double> v) =>
      [for (var d = 0; d <= 100; d++) P(d.toDouble(), v[d] * 100)];

  return Scene(
    caption: [
      'Most people start susceptible. A small group is infected, and no one has recovered yet.',
      'Infections peak when the most people are ill at once. Recoveries then start to outpace new cases.',
      'By day 100 the outbreak has burned out. Most people have recovered, and few remain susceptible.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('Day', 0, 100, unit: 'days'),
        y: Axis('Population', 0, 100, unit: '%'),
        lines: [
          Line('s', curve(s), label: 'Susceptible', tone: 'main'),
          Line('i', curve(inf), label: 'Infected', tone: 'bad'),
          Line('r', curve(rec), label: 'Recovered', tone: 'good'),
        ],
        dots: [
          if (f.step > 0)
            Dot('now', P(now.toDouble(), inf[now] * 100),
                label: f.step == 1 ? 'Peak' : 'Day $now', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Infection rate', beta.toStringAsFixed(2)),
      Value('Peak infected', (inf[peakDay] * 100).round(), unit: '%'),
      Value('Peak day', peakDay),
    ],
  );
}