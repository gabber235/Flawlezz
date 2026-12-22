import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'World War II in Europe, 1939 to 1945',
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
  const years = [1939.7, 1940.5, 1941.5, 1943.1, 1944.4, 1945.35];
  const names = [
    'Poland invaded',
    'France falls',
    'Barbarossa',
    'Stalingrad',
    'D-Day',
    'War ends in Europe',
  ];
  const dates = ['Sep 1939', 'Jun 1940', 'Jun 1941', 'Feb 1943', 'Jun 1944', 'May 1945'];
  const captions = [
    'Germany invades Poland on 1 September 1939, and Britain and France declare war.',
    'In June 1940 German forces overrun France in about six weeks.',
    'On 22 June 1941 Germany invades the Soviet Union in Operation Barbarossa.',
    'At Stalingrad the German Sixth Army is encircled and surrenders in February 1943, a turning point on the Eastern Front.',
    'On 6 June 1944 Allied forces land in Normandy and open a second front in the west.',
    'Germany surrenders on 8 May 1945, ending the war in Europe.',
  ];

  return Scene(
    caption: captions[f.step],
    parts: [
      Timeline(
        from: 1939,
        to: 1946,
        spans: [Span('europe', 1939.7, 1945.35, 'War in Europe')],
        events: [
          for (var i = 0; i <= f.step; i++)
            Event('e$i', years[i], names[i], tone: i == f.step ? 'accent' : 'main'),
        ],
        now: years[f.step],
      ),
    ],
    values: [Value('Date', dates[f.step])],
  );
}