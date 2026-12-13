import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'WWII in Europe, 1939 to 1945',
  steps: [
    'Invasion of Poland',
    'Fall of France',
    'Operation Barbarossa',
    'Battle of Stalingrad',
    'D-Day',
    'End of the war',
  ],
  look: 'map',
);

const years = [1939.7, 1940.45, 1941.45, 1943.1, 1944.45, 1945.35];
const names = ['Poland', 'France', 'Barbarossa', 'Stalingrad', 'D-Day', 'V-E Day'];
const dates = ['1 Sep 1939', 'Jun 1940', '22 Jun 1941', 'Feb 1943', '6 Jun 1944', '8 May 1945'];
const captions = [
  'On 1 September 1939 Germany invaded Poland. Britain and France declared war two days later.',
  'In June 1940 German forces overran France in about six weeks, and France signed an armistice.',
  'On 22 June 1941 Germany invaded the Soviet Union in Operation Barbarossa.',
  'The German assault on Stalingrad failed, and the encircled Sixth Army surrendered in February 1943.',
  'On 6 June 1944 Allied forces landed in Normandy, opening a second front in western Europe.',
  'Germany surrendered on 7 May 1945, and the war in Europe officially ended on 8 May.',
];

Scene frame(Frame f) {
  final i = f.step;
  return Scene(
    caption: captions[i],
    parts: [
      Diagram(things: [
        Prop('europe', 'globe', label: 'Europe', at: P(0, 0), size: 3, tone: 'accent'),
      ]),
      Timeline(
        from: 1939,
        to: 1946,
        now: years[i],
        events: <Event>[
          for (var k = 0; k <= i; k++)
            Event('e$k', years[k], names[k], tone: k == i ? 'accent' : 'main'),
        ],
        spans: [Span('war', 1939, 1945.35, 'War in Europe')],
      ),
    ],
    values: [Value('Date', dates[i])],
  );
}