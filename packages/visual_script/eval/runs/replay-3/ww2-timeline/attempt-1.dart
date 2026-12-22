import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Turning points of the war in Europe, 1939–1945',
  steps: ['Poland', 'France', 'Barbarossa', 'Stalingrad', 'D-Day', 'End of war'],
  look: 'studio',
);

Scene frame(Frame f) {
  final years = [1939.67, 1940.45, 1941.47, 1943.1, 1944.43, 1945.35];
  final names = [
    'Invasion of Poland',
    'Fall of France',
    'Operation Barbarossa',
    'Stalingrad',
    'D-Day',
    'War in Europe ends',
  ];
  final captions = [
    'On 1 September 1939 Germany invaded Poland. Britain and France declared war two days later.',
    'In June 1940 German forces defeated France in about six weeks, leaving Britain fighting alone in the west.',
    'On 22 June 1941 Germany launched Operation Barbarossa, invading the Soviet Union along a vast front.',
    'In February 1943 the German Sixth Army surrendered at Stalingrad, and the Soviet advance turned westward.',
    'On 6 June 1944 Allied forces landed in Normandy, opening a second front in the west.',
    'Germany surrendered on 8 May 1945, ending the war in Europe.',
  ];

  String tone(int i) => f.step == i ? 'accent' : (f.step > i ? 'good' : 'muted');

  return Scene(
    caption: captions[f.step],
    parts: [
      Timeline(
        from: 1939,
        to: 1946,
        now: years[f.step],
        events: [
          for (var i = 0; i < names.length; i++)
            Event('e$i', years[i], names[i], tone: tone(i)),
        ],
        spans: [Span('war', 1939.67, 1945.35, 'War in Europe')],
      ),
    ],
  );
}