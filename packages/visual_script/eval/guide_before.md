# Writing a visual (drawing API)

You write one Dart file for a learning app. It imports `package:visual/visual.dart` (and optionally `dart:math`) and defines two top level functions. The app shows your visual on a stage with a step bar; you draw what is in each step.

```dart
import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Short title',
  steps: ['First', 'Second'],          // one short name per step, 12 at most
  inputs: [Input('speed', 'Speed', 5, min: 1, max: 10, unit: 'm/s')],
);

Scene frame(Frame f) {
  // Build step f.step (0 based) from scratch. Pure function of f.step and inputs.
  return Scene(caption: 'One or two plain sentences.', parts: [Sketch([...])]);
}
```

Read inputs with `f.number('speed')` (double) or `f.integer('speed')` (int).

## Scene

`Scene(caption: '...', parts: [Sketch(shapes)], values: [Value('Speed', 5, unit: 'm/s')])`

- `caption`: what this step shows, at most 150 characters. Plain, adult, no exclamation marks, no praise.
- `values`: up to 4 live readouts drawn in a side panel. A value is a number or a short text.
- Inputs that no shape grabs get a slider automatically.

## Sketch: free drawing

`Sketch([...shapes])` draws in a box 160 wide and 100 tall; x grows to the right, y grows downwards. Every point must stay inside the box. The app scales the box to the stage.

- `Circle(id, P(x, y), r, tone: 'main', fill: true, grab: null)`
- `Rect(id, P(x, y), w, h, tone: 'main', fill: true, grab: null)`: `P` is the top left corner.
- `Seg(id, P(x1, y1), P(x2, y2), tone: 'main', arrow: false, dashed: false, grab: null)`: a line; `arrow: true` puts a head at the end.
- `Poly(id, [P(..), P(..), ...], tone: 'main', closed: false, fill: false)`: a polyline or polygon.
- `Label(id, P(x, y), 'text', tone: 'main', big: false)`: text centred on the point, about 9 units tall (`big`: about 20). Keep labels short and away from lines and other labels.

`grab: 'inputId'` lets the learner drag the shape to change that input; the app works out the mapping by trying input values, so the shape's position must depend on the input.

Tones carry meaning: `'main'`, `'accent'` (the thing that changes now), `'good'`, `'bad'`, `'other'` (a second actor), `'muted'` (background).

Ids must be unique within a step. Keep the same id for the same thing in every step: things with the same id glide between steps.

## Example

```dart
import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Filling a tank',
  steps: ['Empty', 'Filling', 'Full'],
  inputs: [Input('rate', 'Flow rate', 2, min: 1, max: 4, unit: 'L/s')],
);

Scene frame(Frame f) {
  final level = [0.0, 0.5, 1.0][f.step];
  final h = 60 * level;
  return Scene(
    caption: ['The tank starts empty.', 'Water flows in at the chosen rate.', 'The tank is full.'][f.step],
    parts: [
      Sketch([
        Rect('tank', P(50, 20), 60, 60, tone: 'muted', fill: false),
        Rect('water', P(52, 80 - h), 56, h + 0.1, tone: 'main'),
        Seg('pipe', P(20, 12), P(60, 12), tone: 'accent', arrow: true),
        Label('name', P(80, 90), 'Tank'),
      ]),
    ],
    values: [Value('Filled', (level * 100).round(), unit: '%')],
  );
}
```

## Language notes

Most Dart 3 works: classes, records, closures, collection `for` and `if`, `dart:math`. Use plain top level functions, `List`, `Map`, `for` loops and string interpolation. No `async`, no Flutter, no other imports. Write the element type on lists you build (`<P>[]`, `<Shape>[]`): an untyped list is `List<dynamic>` and is refused where a `List<P>` is needed.
