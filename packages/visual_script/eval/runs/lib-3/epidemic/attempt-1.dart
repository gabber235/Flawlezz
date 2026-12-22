import 'package:visual/visual.dart';

const gamma = 0.1; // recovery rate per day

class Run {
  final List<P> s = [];
  final List<P> i = [];
  final List<P> r = [];
  double peakDay = 0;
  double peakI = 0;
}

// SIR model in percent of the population, Euler steps of 0.1 day.
Run simulate(double beta) {
  final run = Run();
  var s = 99.0, i = 1.0, r = 0.0;
  const dt = 0.1;
  for (var k = 0; k <= 1000; k++) {
    final t = k * dt;
    if (k % 5 == 0) {
      run.s.add(P(t, s));
      run.i.add(P(t, i));
      run.r.add(P(t, r));
    }
    if (i > run.peakI) {
      run.peakI = i;
      run.peakDay = t;
    }
    final newInf = beta * s * i / 100 * dt;
    final newRec = gamma * i * dt;
    s -= newInf;
    i += newInf - newRec;
    r += newRec;
  }
  return run;
}

Visual visual() => Visual(
  title: 'An epidemic over 100 days',
  steps: ['Susceptible people', 'Infections peak', 'Recovered people'],
  inputs: [
    Input('beta', 'Infection rate', 0.3, min: 0.05, max: 0.8, unit: '/day'),
  ],
  look: 'studio',
);

Scene frame(Frame f) {
  final run = simulate(f.number('beta'));
  final caption = [
    'Most people start susceptible, and a few are infected.',
    'A higher infection rate moves the peak earlier and makes it higher.',
    'Recovery empties the infected group, and the recovered group keeps growing.',
  ][f.step];
  return Scene(
    caption: caption,
    parts: [
      Chart(
        x: Axis('Day', 0, 100, unit: 'days'),
        y: Axis('Share of people', 0, 100, unit: '%'),
        lines: [
          Line('s', run.s, label: 'Susceptible',
              tone: f.step == 0 ? 'accent' : 'main'),
          Line('i', run.i, label: 'Infected',
              tone: f.step == 1 ? 'accent' : 'bad'),
          Line('r', run.r, label: 'Recovered',
              tone: f.step == 2 ? 'accent' : 'good'),
        ],
        dots: [
          if (f.step == 1)
            Dot('peak', P(run.peakDay, run.peakI), label: 'Peak', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Peak infected', (run.peakI * 10).round() / 10, unit: '%'),
      Value('Peak day', (run.peakDay * 10).round() / 10, unit: 'day'),
    ],
  );
}