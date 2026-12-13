import 'package:visual/visual.dart';

const _pop = 1000.0;
const _gamma = 0.1;

// Daily SIR values [susceptible, infected, recovered] for days 0 to 100.
List<List<double>> _simulate(double beta) {
  var s = 995.0, i = 5.0, r = 0.0;
  final days = <List<double>>[[s, i, r]];
  for (var day = 1; day <= 100; day++) {
    for (var k = 0; k < 10; k++) {
      final infect = beta * s * i / _pop * 0.1;
      final recover = _gamma * i * 0.1;
      s -= infect;
      i += infect - recover;
      r += recover;
    }
    days.add([s, i, r]);
  }
  return days;
}

Visual visual() => Visual(
  title: 'An epidemic over 100 days',
  steps: ['Start', 'Early spread', 'The peak', 'Burn out'],
  inputs: [Input('beta', 'Infection rate', 0.3, min: 0.05, max: 0.8)],
  look: 'city',
);

Scene frame(Frame f) {
  final beta = f.number('beta');
  final data = _simulate(beta);

  var peakDay = 0;
  for (var d = 0; d <= 100; d++) {
    if (data[d][1] > data[peakDay][1]) peakDay = d;
  }
  final peakI = data[peakDay][1];
  final cut = [10, 40, peakDay < 1 ? 1 : peakDay, 100][f.step];

  List<P> curve(int column) =>
      [for (var d = 0; d <= cut; d++) P(d.toDouble(), data[d][column])];

  return Scene(
    caption: [
      'Almost everyone starts susceptible, with a few infected people.',
      'Infections grow fast while most people are still susceptible.',
      'The infected count peaks here, then falls as people recover.',
      'Few people are left to infect, so the epidemic burns out.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('Day', 0, 100, unit: 'd'),
        y: Axis('People', 0, _pop),
        lines: [
          Line('s', curve(0), label: 'Susceptible', tone: 'main'),
          Line('i', curve(1), label: 'Infected', tone: 'bad'),
          Line('r', curve(2), label: 'Recovered', tone: 'good'),
        ],
        dots: [
          if (f.step >= 2)
            Dot('peak', P(peakDay.toDouble(), peakI),
                label: 'Peak', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Infection rate', beta.toStringAsFixed(2)),
      Value('Peak infected', peakI.round()),
      Value('Peak day', peakDay),
    ],
  );
}