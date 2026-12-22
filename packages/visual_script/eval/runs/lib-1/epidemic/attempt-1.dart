import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'An epidemic over 100 days',
  steps: ['Susceptible', 'Infected', 'Recovered'],
  inputs: [Input('beta', 'Infection rate', 0.3, min: 0.1, max: 0.8)],
  look: 'city',
);

Scene frame(Frame f) {
  const population = 1000.0;
  const recoveryRate = 0.1;
  final beta = f.number('beta');

  var s = 990.0, i = 10.0, r = 0.0;
  final sPts = <P>[], iPts = <P>[], rPts = <P>[];
  var peakI = i, peakDay = 0;

  for (var day = 0; day <= 100; day++) {
    final x = day.toDouble();
    sPts.add(P(x, s));
    iPts.add(P(x, i));
    rPts.add(P(x, r));
    if (i > peakI) {
      peakI = i;
      peakDay = day;
    }
    final newInfections = beta * s * i / population;
    final newRecoveries = recoveryRate * i;
    s -= newInfections;
    i += newInfections - newRecoveries;
    r += newRecoveries;
  }

  String hi(int step) => f.step == step ? 'accent' : 'muted';

  return Scene(
    caption: [
      'Susceptible people can catch the disease. Their number falls as infections spread.',
      'Infected people pass the disease on. Their number rises to a peak, then falls.',
      'Recovered people are immune. When infections run out, the epidemic ends.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('Day', 0, 100, unit: 'd'),
        y: Axis('People', 0, 1000),
        lines: [
          Line('s', sPts, label: 'Susceptible', tone: hi(0)),
          Line('i', iPts, label: 'Infected', tone: f.step == 1 ? 'bad' : 'muted'),
          Line('r', rPts, label: 'Recovered', tone: hi(2)),
        ],
        dots: [
          Dot('peak', P(peakDay.toDouble(), peakI), label: 'Peak', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Infection rate', beta),
      Value('Peak infected', peakI.round()),
      Value('Peak day', peakDay),
    ],
  );
}