import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'World War II in Europe, 1939–1945',
  steps: [
    'Invasion of Poland',
    'Fall of France',
    'Barbarossa',
    'Stalingrad',
    'D-Day',
    'End of the war',
  ],
  look: 'studio',
);

Scene frame(Frame f) {
  final events = <(double, String, String)>[
    (1939.67, 'poland', 'Poland invaded'),
    (1940.42, 'france', 'France falls'),
    (1941.47, 'barbarossa', 'Barbarossa'),
    (1943.10, 'stalingrad', 'Stalingrad'),
    (1944.44, 'dday', 'D-Day'),
    (1945.35, 'end', 'War ends in Europe'),
  ];

  final captions = [
    'September 1939: Germany invades Poland. Britain and France declare war two days later.',
    'May–June 1940: Germany defeats France in six weeks, and Britain fights on alone.',
    'June 1941: Germany invades the Soviet Union in Operation Barbarossa, opening the Eastern Front.',
    'February 1943: The German Sixth Army surrenders at Stalingrad, a turning point in the east.',
    'June 1944: Allied landings in Normandy open a second front in western Europe.',
    'May 1945: Germany surrenders on 8 May, ending the war in Europe.',
  ];

  final year = [1939, 1940, 1941, 1943, 1944, 1945][f.step];

  return Scene(
    caption: captions[f.step],
    parts: [
      Timeline(
        from: 1939,
        to: 1946,
        events: <Event>[
          for (var i = 0; i < events.length; i++)
            Event(
              events[i].$2,
              events[i].$1,
              events[i].$3,
              tone: i == f.step ? 'accent' : 'main',
            ),
        ],
        spans: <Span>[
          Span('war', 1939.67, 1945.35, 'War in Europe'),
        ],
      ),
    ],
    values: [Value('Year', year)],
  );
}