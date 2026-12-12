# Writing a visual

You write one short Dart file for a learning app: 25 to 50 lines. It imports `package:visual/visual.dart` (and optionally `dart:math`) and defines two top level functions. You say WHAT is in each step; the app lays it out, places every label clear of everything else, pushes overlapping things apart, animates changes between steps, draws it in light and dark, and adds the step bar. Never compute screen positions for text.

```dart
import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Short title',
  steps: ['First', 'Second'],      // one short name per step
  inputs: [Input('angle', 'Launch angle', 45, min: 10, max: 80, unit: '°')],
  look: 'studio',                  // 'studio' (calm backdrop) or 'field' (sky, hills, ground)
);

Scene frame(Frame f) {             // a pure function of f.step (0 based) and the inputs
  return Scene(caption: '...', parts: [...], values: [...]);
}
```

Read inputs with `f.number('angle')` (double) or `f.integer('angle')` (int).

## Scene

`Scene(caption: '...', parts: [part], values: [Value('Current', 2.5, unit: 'A')])`

- `caption`: what this step shows. Plain and adult: no exclamation marks, no praise.
- `parts`: usually ONE part; at most 3, drawn side by side (a Timeline goes in a strip below).
- `values`: up to 4 live readouts in a side panel; a number or a short text.
- An input becomes draggable when a thing has `grab: 'inputId'`: the app finds the drag path by trying values, so that thing's position must depend on the input. Inputs nothing grabs get a slider.

Same thing, same id in every step: it glides between steps. Ids are unique within a step.

Tones carry meaning: `'main'`, `'accent'` (what changes now), `'good'` (done, correct), `'bad'` (lost, wrong, a limit), `'other'` (a second actor), `'muted'` (background).

Limits the app checks: at most 12 steps; step names 40 characters; caption 180; node labels 24; prop and blob labels 28; link labels 20; token labels 8; value texts 24; timeline at most 10 events.

## Parts

### Diagram: things joined by links

`Diagram(things: [...], links: [...], tokens: [...], groups: [...], layout: 'right')`

Things (all take `at:`, `tone:`, `grab:`):
- `Node(id, 'Label', sub: 'small 2nd line', shape: 'box')`: `'box'`, `'round'` or `'pill'`; text sits inside. Steps, states, graph nodes, array cells, words, letters.
- `Prop(id, kind, label: 'Laptop', size: 1)`: an illustrated object. Kinds: laptop, phone, server, router, database, document, person, house, factory, tree, mountain, cloud, sun, moon, flask, bulb, gear, coin, pin, flag, clock, ball, box, car, ship, heart, drop, leaf, battery, magnet, note, star.
- `Atom(id, 'O')`: a ball with its element symbol; join atoms with `Link(a, b, style: 'bond')` (or `'double'`, `'triple'`).
- `Blob(id, label: 'Nucleus', w: 2, h: 1.4)`: a soft region (cell, organ, chamber, country, sea). `w`, `h` in the diagram's units; things placed within it sit on top.

Placement, one of:
- every thing gets `at: P(x, y)` in your own units: x right, y DOWN, about 1 unit between neighbours. The app scales and centres it.
- no thing gets `at`, and `layout` places them from the links: `'right'` (a flow), `'down'` (a tree), `'ring'` (a cycle, list order), `'row'` (list order).

- `Link(fromId, toId, label: '', style: 'arrow', tone: 'muted', bend: 0)`: styles `'arrow'`, `'line'`, `'dashed'`, `'both'`, `'bond'`, `'double'`, `'triple'`. `bend: 0.3` curves it.
- `Token(id, fromId, toId, at: 0.5, label: 'SYN', tone: 'accent')`: something moving along an existing link (packet, blood, a message, a caravan). Leave `at` out to make it loop by itself.
- `Group(id, label: 'Subnet', around: ['a', 'b'])`: a frame around things.

### Chart: axes with lines, dots and arrows (y grows UP)

`Chart(x: Axis('Time', 0, 10, unit: 's'), y: Axis('Height', 0, 50, unit: 'm'), lines: [...], dots: [...], arrows: [...], ground: false)`
- `Line(id, [P(x, y), ...], label: 'Path', tone: 'main', dashed: false, fill: false)`: build points in a loop (about 40 for a curve). `fill: true` closes and shades it (a square, an area, a region).
- `Dot(id, P(x, y), label: 'Vertex', tone: 'accent', grab: null)`
- `Arrow(id, P(x1, y1), P(x2, y2), label: 'v', grab: null)`: with `grab`, the learner drags its tip.
- Keep dots and arrows inside the axes. `ground: true` draws the x axis as the ground.

### Timeline

`Timeline(from: 1939, to: 1946, events: [Event(id, 1944.4, 'D-Day', tone: 'accent')], spans: [Span(id, 1939, 1945, 'War in Europe')], now: 1944)`

### Bars

`Bars([Bar(id, 5, label: 'A'), ...], max: 10, unit: '', title: '')`: in list order; reorder the list and the bars slide (sorting). Give `max` so the scale stays put. Bar labels: a few characters.

### Sketch (last resort)

`Sketch([Circle(id, P(x, y), r), Rect(id, P(x, y), w, h), Seg(id, P(..), P(..), arrow: true), Poly(id, [P(..)], closed: true), Label(id, P(x, y), 'text')])`: a 160 by 100 box, y down; you place text yourself, so prefer the parts above.

## Idioms

```dart
String hi(int i) => f.step == i ? 'accent' : 'main';      // highlight the thing of this step
final caption = ['First sentence.', 'Second.', 'Third.'][f.step];
if (f.step >= 2) Token('p', 'a', 'b', at: 0.5),           // inside a list: show from step 3 on
```

## Example

```dart
import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'A request to a web server',
  steps: ['Send', 'Look up', 'Answer'],
  inputs: [Input('delay', 'Network delay', 40, min: 10, max: 200, unit: 'ms')],
);

Scene frame(Frame f) {
  final d = f.integer('delay');
  String hi(int i) => f.step == i ? 'accent' : 'main';
  return Scene(
    caption: [
      'The browser sends a request to the server.',
      'The server reads the page from its database.',
      'The page travels back; the round trip took ${2 * d + 15} ms.',
    ][f.step],
    parts: [
      Diagram(
        things: [
          Prop('pc', 'laptop', label: 'Browser', at: P(0, 1), tone: hi(0)),
          Prop('web', 'server', label: 'Web server', at: P(2, 1), tone: hi(1)),
          Prop('db', 'database', label: 'Database', at: P(3.4, 1)),
        ],
        links: [Link('pc', 'web', label: '$d ms', style: 'both'), Link('web', 'db', style: 'both')],
        tokens: [
          if (f.step == 0) Token('msg', 'pc', 'web', label: 'GET'),
          if (f.step == 2) Token('msg', 'web', 'pc', label: 'page', tone: 'good'),
        ],
      ),
    ],
    values: [Value('Round trip', f.step == 2 ? 2 * d + 15 : 0, unit: 'ms')],
  );
}
```

## Language notes

Most Dart 3 works: classes, records, closures, collection `for` and `if`, `dart:math`. No `async`, no Flutter, no other imports. Write the element type on lists you build (`<P>[]`, `<Thing>[]`): an untyped list is `List<dynamic>` and is refused where a `List<P>` is needed.
