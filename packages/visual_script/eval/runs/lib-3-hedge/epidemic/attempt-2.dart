import 'dart:math';

import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'SIR epidemic over 100 days',
  steps: ['Day 0', 'Day 25', 'Day 50', 'Day 75', 'Day 100'],
  inputs: [Input('beta', 'Infection rate', 0.3, min: 0.1, max: 0.6)],
  look: 'city',
);

// Daily SIR model for 1000 people, 10 starting infections, recovery rate 0.1.
// Returns [susceptible, infected, recovered] for days 0 to 100.
List<List<double>> simulate(double beta) {
  const gamma = 0.1;
  const n = 1000.0;
  var s = 990.0, i = 10.0, r = 0.0;
  final out = <List<double>>[];
  for (var day = 0; day <= 100; day++) {
    out.add([s, i, r]);
    for (var k = 0; k < 10; k++) {
      const dt = 0.1;
      final newInf = beta * s * i / n * dt;
      final rec = gamma * i * dt;
      s -= newInf;
      i += newInf - rec;
      r += rec;
    }
  }
  return out;
}

Scene frame(Frame f) {
  final beta = f.number('beta');
  final days = [0, 25, 50, 75, 100][f.step];
  final run = simulate(beta);

  var peakDay = 0;
  for (var d = 0; d <= 100; d++) {
    if (run[d][1] > run[peakDay][1]) peakDay = d;
  }
  final peak = run[peakDay][1];
  final now = run[days];
  final last = max(days, 1);

  List<P> curve(int k) =>
      [for (var d = 0; d <= last; d++) P(d.toDouble(), run[d][k])];

  return Scene(
    caption: [
      'Day 0: almost everyone is susceptible and only a few are infected.',
      'Infections grow fast while most people can still catch the disease.',
      'Infections peak when the most people are infected at once.',
      'Recovery now outpaces new infections, and susceptible people run low.',
      'By day 100 the outbreak is over. A higher infection rate moves the peak earlier and higher.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('Day', 0, 100, unit: 'd'),
        y: Axis('People', 0, 1000),
        lines: [
          Line('s', curve(0), label: 'Susceptible', tone: 'main'),
          Line('i', curve(1), label: 'Infected', tone: 'bad'),
          Line('r', curve(2), label: 'Recovered', tone: 'good'),
        ],
        dots: [
          Dot('ps', P(days.toDouble(), now[0]),
              label: '${now[0].round()}', tone: 'main'),
          Dot('pi', P(days.toDouble(), now[1]),
              label: '${now[1].round()}', tone: 'bad'),
          Dot('pr', P(days.toDouble(), now[2]),
              label: '${now[2].round()}', tone: 'good'),
          Dot('peak', P(peakDay.toDouble(), peak),
              label: 'Peak', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Infected now', now[1].round()),
      Value('Peak infected', peak.round()),
      Value('Peak day', peakDay),
    ],
  );
}