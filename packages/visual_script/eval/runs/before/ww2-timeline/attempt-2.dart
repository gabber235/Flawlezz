import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Turning points of the Second World War in Europe',
  steps: ['Poland', 'France', 'Barbarossa', 'Stalingrad', 'D-Day', 'Victory'],
  inputs: [],
);

class Ev {
  final String name;
  final int year;
  final double t; // years after 1939
  final double labelY; // height of the label in the sketch
  const Ev(this.name, this.year, this.t, this.labelY);
}

const events = <Ev>[
  Ev('Poland', 1939, 0.67, 28),
  Ev('France', 1940, 1.45, 70),
  Ev('Barbarossa', 1941, 2.47, 28),
  Ev('Stalingrad', 1943, 3.1, 80),
  Ev('D-Day', 1944, 4.43, 28),
  Ev('Victory', 1945, 5.35, 70),
];

const captions = [
  'On 1 September 1939 Germany invades Poland. Britain and France declare war two days later.',
  'In May and June 1940 German forces break through France. Paris falls and France signs an armistice.',
  'On 22 June 1941 Germany invades the Soviet Union in Operation Barbarossa, opening the Eastern Front.',
  'At Stalingrad the German Sixth Army is encircled and surrenders in February 1943, a major turning point.',
  'On 6 June 1944 Allied forces land in Normandy on D-Day, opening a second front in western Europe.',
  'Germany surrenders in May 1945. The war in Europe ends with Victory in Europe (VE) Day.',
];

double xOf(double t) => 10 + t * 140 / 6;

String toneFor(int i, int s) => i < s ? 'main' : (i == s ? 'accent' : 'muted');

// Text always uses the palette ink ('main'), or 'accent' for the current event.
String labelToneFor(int i, int s) => i == s ? 'accent' : 'main';

Scene frame(Frame f) {
  final s = f.step;
  final e = events[s];
  final xNow = xOf(e.t);

  return Scene(
    caption: captions[s],
    parts: [
      Sketch([
        Seg('axis', P(10, 50), P(150, 50), tone: 'muted'),
        Rect('progress', P(10, 48), xNow - 10, 4, tone: 'main'),
        for (var y = 0; y <= 6; y++) ...[
          Seg('tick$y', P(xOf(y.toDouble()), 47), P(xOf(y.toDouble()), 53), tone: 'muted'),
          Label('year$y', P(xOf(y.toDouble()), 92), '${1939 + y}', tone: 'main'),
        ],
        for (final ev in events) ...[
          Seg(
            'leader_${ev.name}',
            P(xOf(ev.t), ev.labelY < 50 ? 47.0 : 53.0),
            P(xOf(ev.t), ev.labelY < 50 ? ev.labelY + 6 : ev.labelY - 4),
            tone: toneFor(events.indexOf(ev), s),
          ),
          Label(
            'label_${ev.name}',
            P(xOf(ev.t), ev.labelY),
            ev.name,
            tone: labelToneFor(events.indexOf(ev), s),
          ),
        ],
        Circle('now', P(xNow, 50), 3, tone: 'accent'),
      ]),
    ],
    values: [
      Value('Year', e.year),
      Value('Event', e.name),
    ],
  );
}