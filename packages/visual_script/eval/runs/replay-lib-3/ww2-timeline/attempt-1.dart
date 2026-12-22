import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'War in Europe, 1939 to 1945',
  steps: [
    'Invasion of Poland',
    'Fall of France',
    'Operation Barbarossa',
    'Stalingrad',
    'D-Day',
    'End of the war',
  ],
  look: 'map',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : (f.step > i ? 'main' : 'muted');

  final captions = [
    'On 1 September 1939 Germany invaded Poland. Britain and France declared war.',
    'In June 1940 German forces broke through France and took Paris.',
    'On 22 June 1941 Germany attacked the Soviet Union in Operation Barbarossa.',
    'The Soviet victory at Stalingrad, ending in February 1943, turned the Eastern Front.',
    'On 6 June 1944 Allied forces landed in Normandy and opened a second front in the West.',
    'Germany surrendered in May 1945, and the war in Europe ended.',
  ];

  final dates = ['1 Sep 1939', 'June 1940', '22 Jun 1941', 'Feb 1943', '6 Jun 1944', 'May 1945'];

  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(things: [
        Blob('de', label: 'Germany', at: P(2, 3), w: 2.4, h: 2.2, tone: 'other'),
        Blob('pl', label: 'Poland', at: P(4, 2.4), w: 1.6, h: 1.4, tone: hi(0)),
        Blob('fr', label: 'France', at: P(-0.8, 3.4), w: 1.8, h: 1.8, tone: hi(1)),
        Blob('su', label: 'Soviet Union', at: P(7, 2.2), w: 4.4, h: 3.6, tone: hi(2)),
        Prop('nor', 'ship', label: 'Normandy', at: P(-0.2, 1.4), size: 0.9, tone: hi(4)),
        Prop('stal', 'flag', label: 'Stalingrad', at: P(7.2, 3.6), size: 0.8, tone: hi(3)),
        Prop('berlin', 'castle', label: 'Berlin', at: P(2.4, 1.2), size: 0.9, tone: hi(5)),
      ]),
      Timeline(
        from: 1939,
        to: 1946,
        spans: [Span('war', 1939, 1945.36, 'War in Europe')],
        events: [
          if (f.step >= 0) Event('e0', 1939.7, 'Poland', tone: hi(0)),
          if (f.step >= 1) Event('e1', 1940.45, 'France falls', tone: hi(1)),
          if (f.step >= 2) Event('e2', 1941.45, 'Barbarossa', tone: hi(2)),
          if (f.step >= 3) Event('e3', 1943.1, 'Stalingrad', tone: hi(3)),
          if (f.step >= 4) Event('e4', 1944.43, 'D-Day', tone: hi(4)),
          if (f.step >= 5) Event('e5', 1945.36, 'War ends', tone: hi(5)),
        ],
      ),
    ],
    values: [Value('Date', dates[f.step])],
  );
}