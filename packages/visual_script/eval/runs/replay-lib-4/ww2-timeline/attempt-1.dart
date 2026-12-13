import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'WWII in Europe, 1939 to 1945',
  steps: ['Invasion of Poland', 'Fall of France', 'Barbarossa', 'Stalingrad', 'D-Day', 'End of the war'],
  look: 'map',
);

Scene frame(Frame f) {
  final years = [1939.7, 1940.5, 1941.5, 1943.0, 1944.5, 1945.3];
  final captions = [
    'In September 1939 Germany invaded Poland, and Britain and France declared war.',
    'In June 1940 German forces overran France in six weeks and took Paris.',
    'In June 1941 Germany invaded the Soviet Union in Operation Barbarossa.',
    'The Soviet victory at Stalingrad in early 1943 turned the war in the east.',
    'On 6 June 1944 Allied forces landed in Normandy and opened a western front.',
    'Germany surrendered in May 1945, ending the war in Europe.',
  ];
  final i = f.step;
  final events = <Event>[];
  final names = ['Poland', 'France', 'Barbarossa', 'Stalingrad', 'D-Day', 'VE Day'];
  for (var k = 0; k <= i; k++) {
    events.add(Event('e$k', years[k], names[k], tone: k == i ? 'accent' : 'main'));
  }
  return Scene(
    caption: captions[i],
    parts: [
      Timeline(
        from: 1939,
        to: 1946,
        events: events,
        spans: [Span('war', 1939, 1945, 'War in Europe')],
        now: years[i].round(),
      ),
    ],
    values: [
      Value('Year', years[i].floor().toString()),
      Value('Event', names[i]),
    ],
  );
}