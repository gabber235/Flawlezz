import 'package:visual/visual.dart';

class _Event {
  final String name;
  final String date;
  final double year;
  final bool above;
  final String caption;

  const _Event(this.name, this.date, this.year, this.above, this.caption);
}

const _events = <_Event>[
  _Event(
    'Poland',
    '1 Sep 1939',
    1939.67,
    true,
    'On 1 September 1939 Germany invaded Poland. Britain and France declared war two days later.',
  ),
  _Event(
    'France',
    'Jun 1940',
    1940.45,
    false,
    'In June 1940 German forces defeated France in about six weeks, and Britain stood alone in the west.',
  ),
  _Event(
    'Barbarossa',
    '22 Jun 1941',
    1941.47,
    true,
    'On 22 June 1941 Germany launched Operation Barbarossa, the invasion of the Soviet Union.',
  ),
  _Event(
    'Stalingrad',
    'Feb 1943',
    1943.1,
    false,
    'The Soviet victory at Stalingrad, completed in February 1943, turned the war in the east.',
  ),
  _Event(
    'D-Day',
    '6 Jun 1944',
    1944.43,
    true,
    'On 6 June 1944 Allied forces landed in Normandy and opened a second front in western Europe.',
  ),
  _Event(
    'Victory',
    'May 1945',
    1945.36,
    false,
    'Germany surrendered in May 1945, and the war in Europe ended.',
  ),
];

double xOf(double year) => 8 + (year - 1939) * 144 / 7;

Visual visual() => Visual(
  title: 'World War II in Europe, 1939 to 1945',
  steps: ['Poland', 'France', 'Barbarossa', 'Stalingrad', 'D-Day', 'Victory'],
  inputs: [],
);

Scene frame(Frame f) {
  final s = f.step;
  final current = _events[s];
  final shapes = <Shape>[];

  shapes.add(Seg('axis', P(8, 50), P(152, 50), tone: 'muted'));

  for (var y = 0; y <= 6; y++) {
    final x = xOf(1939.0 + y);
    shapes.add(Seg('tick$y', P(x, 47), P(x, 53), tone: 'muted'));
    shapes.add(Label('year$y', P(x, 58), '${1939 + y}', tone: 'muted'));
  }

  for (var i = 0; i < _events.length; i++) {
    final e = _events[i];
    final tone = i == s ? 'accent' : (i < s ? 'main' : 'muted');
    final x = xOf(e.year);
    final labelY = e.above ? 28.0 : 74.0;
    final stemEnd = e.above ? 33.0 : 69.0;

    shapes.add(Seg('stem$i', P(x, 50), P(x, stemEnd), tone: tone, dashed: true));
    shapes.add(Circle('dot$i', P(x, 50), 2.5, tone: tone));
    shapes.add(Label('name$i', P(x, labelY), e.name, tone: tone));
  }

  return Scene(
    caption: current.caption,
    parts: [Sketch(shapes)],
    values: [
      Value('Date', current.date),
      Value('Turning point', '${s + 1} of ${_events.length}'),
    ],
  );
}