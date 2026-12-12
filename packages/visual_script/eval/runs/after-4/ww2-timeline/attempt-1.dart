import 'package:visual/visual.dart';

const turning = [
  ('Poland', 1939.7, 'Germany invades Poland. Britain and France declare war on Germany.'),
  ('France', 1940.45, 'France falls in six weeks. Britain fights on alone.'),
  ('Barbarossa', 1941.47, 'Germany invades the Soviet Union in June 1941.'),
  ('Stalingrad', 1943.1, 'The German Sixth Army surrenders at Stalingrad in February 1943.'),
  ('D-Day', 1944.43, 'Allied forces land in Normandy on 6 June 1944.'),
  ('Victory', 1945.35, 'Germany surrenders on 8 May 1945, and the war in Europe ends.'),
];

Visual visual() => Visual(
  title: 'World War II in Europe, 1939–1945',
  steps: [for (final t in turning) t.$1],
  look: 'studio',
);

Scene frame(Frame f) {
  final now = turning[f.step];
  return Scene(
    caption: now.$3,
    parts: [
      Timeline(
        from: 1939,
        to: 1946,
        events: <Event>[
          for (var i = 0; i < turning.length; i++)
            Event(
              'e$i',
              turning[i].$2,
              turning[i].$1,
              tone: i == f.step
                  ? 'accent'
                  : i < f.step
                      ? 'main'
                      : 'muted',
            ),
        ],
        spans: [Span('war', 1939.7, 1945.35, 'War in Europe')],
        now: now.$2,
      ),
    ],
  );
}