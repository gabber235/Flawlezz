import 'package:visual/visual.dart';

List<List<double>> simulate(double beta) {
  const n = 1000.0, gamma = 0.1, dt = 0.1;
  var s = 990.0, i = 10.0, r = 0.0;
  final out = <List<double>>[[0, s, i, r]];
  for (var k = 1; k <= 1000; k++) {
    final newInf = beta * s * i / n;
    final newRec = gamma * i;
    s -= newInf * dt;
    i += (newInf - newRec) * dt;
    r += newRec * dt;
    if (k % 10 == 0) out.add([k * dt, s, i, r]);
  }
  return out;
}

Visual visual() => Visual(
      title: 'Epidemic over 100 days',
      steps: ['Start', 'Spreading', 'Peak', 'Recovery'],
      inputs: [Input('rate', 'Infection rate', 0.3, min: 0.1, max: 0.6)],
      look: 'body',
    );

Scene frame(Frame f) {
  final data = simulate(f.number('rate'));

  var peakDay = 0;
  for (var k = 0; k < data.length; k++) {
    if (data[k][2] > data[peakDay][2]) peakDay = k;
  }
  final days = [0, peakDay ~/ 2, peakDay, 100];
  final day = days[f.step];
  final row = data[day];

  List<P> curve(int col) => [for (final d in data) P(d[0], d[col])];

  return Scene(
    caption: [
      'Most people start susceptible, and a few are infected.',
      'Infected people pass the illness on, so the infected group grows.',
      'The peak is the day with the most people infected at once.',
      'Infections fall as the recovered group grows and susceptible people run out.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('Day', 0, 100, unit: 'd'),
        y: Axis('People', 0, 1000),
        lines: [
          Line('s', curve(1), label: 'Susceptible', tone: 'other'),
          Line('i', curve(2), label: 'Infected', tone: f.step == 2 ? 'accent' : 'bad'),
          Line('r', curve(3), label: 'Recovered', tone: 'good'),
        ],
        dots: [
          Dot('dS', P(day.toDouble(), row[1]), label: 'S', tone: 'other'),
          Dot('dI', P(day.toDouble(), row[2]), label: 'I', tone: 'accent'),
          Dot('dR', P(day.toDouble(), row[3]), label: 'R', tone: 'good'),
        ],
      ),
    ],
    values: [
      Value('Day', day),
      Value('Infected now', row[2].round()),
      Value('Peak day', peakDay),
      Value('Peak infected', data[peakDay][2].round()),
    ],
  );
}