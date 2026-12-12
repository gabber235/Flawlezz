import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'WWII in Europe, 1939 to 1945',
  steps: [
    'Invasion of Poland',
    'Fall of France',
    'Operation Barbarossa',
    'Battle of Stalingrad',
    'D-Day',
    'End of the war in Europe',
  ],
  look: 'map',
);

Scene frame(Frame f) {
  final s = f.step;
  final years = [1939, 1940, 1941, 1942, 1944, 1945];
  final exact = [1939.7, 1940.4, 1941.5, 1942.9, 1944.4, 1945.4];
  final names = ['Poland', 'France', 'Barbarossa', 'Stalingrad', 'D-Day', 'V-E Day'];
  final captions = [
    'Germany invades Poland on 1 September 1939. Britain and France declare war two days later.',
    'In May and June 1940, German forces break through the Ardennes and France surrenders within six weeks.',
    'On 22 June 1941 Germany invades the Soviet Union, opening the Eastern Front.',
    'Fighting at Stalingrad ends in February 1943, when the encircled German Sixth Army surrenders.',
    'On 6 June 1944 Allied forces land in Normandy and open a second front in the west.',
    'Germany surrenders on 7 and 8 May 1945, ending the war in Europe.',
  ];

  String tone(int i) => i == s ? 'accent' : i < s ? 'main' : 'muted';

  return Scene(
    caption: captions[s],
    parts: [
      Timeline(
        from: 1939,
        to: 1946,
        now: years[s],
        events: [
          for (var i = 0; i < names.length; i++)
            Event('e$i', exact[i], names[i], tone: tone(i)),
        ],
        spans: [
          Span('war', 1939, 1945, 'War in Europe'),
          Span('east', 1941, 1945, 'Eastern Front'),
        ],
      ),
    ],
    values: [
      Value('Date', ['1 Sep 1939', 'May to Jun 1940', '22 Jun 1941', 'Nov 1942 to Feb 1943', '6 Jun 1944', '8 May 1945'][s]),
    ],
  );
}