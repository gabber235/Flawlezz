import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Second World War in Europe',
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
  final years = [1939.7, 1940.5, 1941.5, 1943.1, 1944.4, 1945.35];
  final names = [
    'Poland invaded',
    'France falls',
    'Barbarossa',
    'Stalingrad',
    'D-Day',
    'Germany surrenders',
  ];
  final ids = ['poland', 'france', 'barbarossa', 'stalingrad', 'dday', 'end'];
  final nowYears = [1939, 1940, 1941, 1943, 1944, 1945];

  final events = <Event>[
    for (var i = 0; i < ids.length; i++)
      Event(
        ids[i],
        years[i],
        names[i],
        tone: i == f.step
            ? 'accent'
            : i < f.step
                ? 'main'
                : 'muted',
      ),
  ];

  return Scene(
    caption: [
      'Germany invades Poland on 1 September 1939, and Britain and France declare war.',
      'In May and June 1940 German forces overrun France, leaving Britain fighting alone.',
      'In June 1941 Germany attacks the Soviet Union, opening the Eastern Front.',
      'The Soviet victory at Stalingrad in early 1943 turns the war against Germany.',
      'On 6 June 1944 Allied forces land in Normandy and open a second front in the west.',
      'Germany surrenders in May 1945, ending the war in Europe.',
    ][f.step],
    parts: [
      Timeline(
        from: 1939,
        to: 1946,
        events: events,
        spans: [
          Span('war', 1939.7, 1945.35, 'War in Europe'),
          Span('east', 1941.5, 1945.35, 'Eastern Front'),
        ],
        now: nowYears[f.step],
      ),
    ],
    values: [
      Value('Year', nowYears[f.step].toString()),
      Value('Event', names[f.step]),
    ],
  );
}