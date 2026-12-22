import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'War in Europe, 1939 to 1945',
  steps: ['Poland', 'France', 'Barbarossa', 'Stalingrad', 'D-Day', 'The end'],
  look: 'map',
);

Scene frame(Frame f) {
  const years = [1939.67, 1940.45, 1941.47, 1942.9, 1944.43, 1945.35];
  const names = ['Poland', 'France', 'Barbarossa', 'Stalingrad', 'D-Day', 'End of war'];
  const dates = ['Sep 1939', 'Jun 1940', 'Jun 1941', 'Aug 1942 to Feb 1943', 'Jun 1944', 'May 1945'];
  const captions = [
    'Germany invades Poland on 1 September 1939. Britain and France declare war two days later.',
    'In June 1940 German forces overrun France in six weeks, and France signs an armistice.',
    'On 22 June 1941 Germany launches Operation Barbarossa and invades the Soviet Union.',
    'The battle of Stalingrad ends in February 1943 and becomes the turning point on the Eastern Front.',
    'On 6 June 1944 Allied forces land in Normandy and open a second front in western Europe.',
    'Germany surrenders in May 1945, and the war in Europe ends.',
  ];
  final s = f.step;
  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: [
          Subject(
            'w',
            'world-map-continents',
            at: P(0, 0),
            size: 4,
            spots: [Spot('europe', label: names[s], tone: 'accent')],
            params: [Param('zones', 0)],
          ),
        ],
        links: s == 4
            ? [Link('w.britain', 'w.west-europe', label: 'Invasion', tone: 'accent')]
            : <Link>[],
      ),
      Timeline(
        from: 1939,
        to: 1946,
        events: [
          for (var i = 0; i < 6; i++)
            Event('e$i', years[i], names[i], tone: i == s ? 'accent' : 'muted'),
        ],
        spans: [Span('war', 1939.67, 1945.35, 'War in Europe')],
        now: years[s],
      ),
    ],
    values: [Value('Date', dates[s])],
  );
}