import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'World War II in Europe, 1939-1945',
  steps: [
    'Invasion of Poland',
    'Fall of France',
    'Operation Barbarossa',
    'Stalingrad',
    'D-Day',
    'End of the war',
  ],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;

  final ids = ['poland', 'france', 'barbarossa', 'stalingrad', 'dday', 'vday'];
  final years = [1939.7, 1940.5, 1941.5, 1943.1, 1944.4, 1945.35];
  final labels = [
    'Invasion of Poland',
    'Fall of France',
    'Operation Barbarossa',
    'Stalingrad surrender',
    'D-Day landings',
    'Germany surrenders',
  ];
  final dates = [
    '1 Sep 1939',
    '22 Jun 1940',
    '22 Jun 1941',
    '2 Feb 1943',
    '6 Jun 1944',
    '8 May 1945',
  ];
  final captions = [
    'On 1 September 1939 Germany invaded Poland. Britain and France declared war two days later.',
    'In May 1940 Germany struck through the Ardennes. France signed an armistice in June, and Britain fought on alone.',
    'On 22 June 1941 Germany invaded the Soviet Union in Operation Barbarossa, opening the Eastern Front.',
    'At Stalingrad the German Sixth Army surrendered in February 1943, a decisive defeat on the Eastern Front.',
    'On 6 June 1944 Allied forces landed in Normandy, opening a second front in western Europe.',
    'Germany surrendered on 8 May 1945 (V-E Day), ending the war in Europe.',
  ];

  return Scene(
    caption: captions[s],
    parts: [
      Timeline(
        from: 1939,
        to: 1946,
        now: years[s],
        spans: [Span('war', 1939.7, 1945.35, 'War in Europe')],
        events: [
          for (var i = 0; i < ids.length; i++)
            Event(
              ids[i],
              years[i],
              labels[i],
              tone: i == s ? 'accent' : (i < s ? 'good' : 'muted'),
            ),
        ],
      ),
    ],
    values: [Value('Date', dates[s])],
  );
}