import 'package:visual/visual.dart';

class Milestone {
  final String id;
  final double year;
  final String label;
  final String caption;
  const Milestone(this.id, this.year, this.label, this.caption);
}

const milestones = [
  Milestone('poland', 1939.67, 'Invasion of Poland',
      'On 1 September 1939 Germany invades Poland. Britain and France declare war two days later.'),
  Milestone('france', 1940.46, 'Fall of France',
      'In June 1940 German forces defeat France in about six weeks and occupy the north.'),
  Milestone('barbarossa', 1941.47, 'Operation Barbarossa',
      'On 22 June 1941 Germany invades the Soviet Union in Operation Barbarossa.'),
  Milestone('stalingrad', 1943.09, 'Stalingrad',
      'In February 1943 the German Sixth Army surrenders at Stalingrad, a turning point on the Eastern Front.'),
  Milestone('dday', 1944.43, 'D-Day',
      'On 6 June 1944 Allied forces land in Normandy and open a western front.'),
  Milestone('end', 1945.35, 'End of the war',
      'Germany surrenders on 8 May 1945, and the war in Europe ends.'),
];

Visual visual() => Visual(
      title: 'WWII in Europe, 1939-1945',
      steps: [for (final m in milestones) m.label],
      look: 'map',
    );

Scene frame(Frame f) {
  final now = milestones[f.step];
  return Scene(
    caption: now.caption,
    parts: [
      Timeline(
        from: 1939,
        to: 1946,
        spans: [Span('war', 1939.67, 1945.35, 'War in Europe')],
        events: [
          for (var i = 0; i <= f.step; i++)
            Event(
              milestones[i].id,
              milestones[i].year,
              milestones[i].label,
              tone: i == f.step ? 'accent' : 'main',
            ),
        ],
        now: now.year,
      ),
    ],
    values: [Value('Turning point', f.step + 1)],
  );
}