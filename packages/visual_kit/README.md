# visual_kit

The parts Flawlezz visuals are built from: a stage lit for the time of day, the standard step bar and its controller, objects the learner grabs, quiet ambient motion, free drawing, the chat card and full screen player, and a layout check that tells the tutor what looks wrong. The look follows the approved concepts in `docs/rewrite/design/`.

Two scenes are rebuilt with the kit alone, the way a tutor program would write them: `lib/scenes/tcp_slow_start.dart` and `lib/scenes/projectile.dart`. The catalogue of every part is the Widgetbook app in `widgetbook/`.

## The parts

| Part                                      | What it is                                                                                                                                                                                                                                                                                            |
| ----------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `VisualSpec`, `StepPart`, `InputSpec`     | What a visual declares: its parts (name, length, inputs it glides to, whether a grab replays it) and its inputs (range and snap). Plain data.                                                                                                                                                         |
| `SceneController`                         | The live state: which part plays, how far, paused, inputs, the event log. The step bar, grabs, keys and the tutor all change the visual through it. It owns no ticker, so tests drive time exactly.                                                                                                   |
| `Stage`, `StageLayout`, `SceneView`       | The rounded window a scene plays in. A scene draws in scene units: about 600 tall full screen (less on a short phone, 300 as a chat object), as wide as the screen's shape allows, at 0.8 to 1.2 pixels per unit so phone text stays readable. `contentBottom` is where the step bar starts.          |
| `StagePalette`, `StageTheme`, `StageType` | Colours by role for the night stage (dark mode) and daylight (light mode), and the type scale (Fredoka for what the eye lands on, Lexend for labels). The app puts one `StageTheme` at its root from its own brightness; without it the platform's brightness decides.                                |
| `Landscape`                               | Sky to horizon and ground below; stars that twinkle at night, clouds that drift by day; moon or sun; optional hills, lit trees, grass.                                                                                                                                                                |
| `Sketch`, `Shape`, `Fill`, `SketchPath`   | Free drawing in scene units: circles, ovals, boxes, lines, paths, polygons, with gradients, dashes, glow (strong at night, faint by day) and drop shadows (daylight). `SketchPath` knows its length, so things travel along it.                                                                       |
| `Place`, `SceneText`                      | Put any widget at a point with an anchor; text in the roles caption, big, value, label, note, with a soft halo in the stage's light. Text is always a widget, never painted, so the layout check can measure it.                                                                                      |
| `Grabbable`, `GrabRule`                   | An object the learner drags. `GrabRule.line` maps a drag along a line to one input; `GrabRule.polar` maps a drag around a pivot to an angle and a length. A quiet pulsing ring and a short hint show until the first grab. Arrow keys move it, Enter lets go. Each grab is reported as a `GrabEvent`. |
| `Ambient`, `Spin`, `Bob`                  | Quiet life as pure functions of the ambient clock: twinkle, flicker, bob, drift, spin. Everything stands still under reduced motion.                                                                                                                                                                  |
| `StepBar`                                 | The one step control, the Flutter twin of `steps.js`: segments that fill, previous, play or pause, next, the part's name. A part waits at its end and next glows; previous and next run the scene four times as fast to the chosen part; past segments are full.                                      |
| `VisualPlayer`                            | A visual at full size: stage, step bar, Space and arrow keys, Escape to close, and the turn sideways prompt on a phone held upright (time stands still meanwhile).                                                                                                                                    |
| `VisualCard`                              | The small chat presentation: the scene's compact form, no caption or step bar. A tap opens it full screen; its events arrive on the card's controller.                                                                                                                                                |
| `TurnSidewaysPrompt`                      | A phone that turns on its side, and one sentence.                                                                                                                                                                                                                                                     |
| `checkLayout`                             | Finds what runs but looks wrong: a row or column that overflows, text off the stage, under the step bar, cut off or clipped, overlapping text, text covered by a shape, low contrast, text under 10 px. Each problem is one sentence the tutor can act on.                                            |

## Visuals as data: the board

A tutor that must produce a good visual in seconds should not lay out text or pick colours. `package:visual_kit/board.dart` lets it describe what is in each step as plain data, and the kit does the rest:

| Part                                                                    | What it is                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        |
| ----------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `Visual`, `Input`, `Frame`, `Scene`, `Value`                            | The title, step names and inputs; `frame(Frame)` returns one `Scene` per step: a caption, up to three parts side by side, and live values in a side panel.                                                                                                                                                                                                                                                                                                                                                                        |
| `Diagram` with `Node`, `Prop`, `Atom`, `Blob`, `Link`, `Token`, `Group` | Things joined by links. Positions are the tutor's own grid units, fitted to the stage (x and y scale separately, so a wide phone spreads a diagram instead of squeezing it), or left out and placed from the links (`right`, `down`, `ring`, `row`). Props are 32 illustrated objects; atoms carry element colours; blobs are soft regions; tokens travel along links or loop by themselves.                                                                                                                                      |
| `Chart` with `Axis`, `Line`, `Dot`, `Arrow`                             | Axes with round ticks, lines (dashed or filled), dots and arrows.                                                                                                                                                                                                                                                                                                                                                                                                                                                                 |
| `Timeline` with `Event`, `Span`; `Bars` with `Bar`                      | Events placed with leader lines; spans in lanes; bars that slide to new places by id.                                                                                                                                                                                                                                                                                                                                                                                                                                             |
| `Sketch` with `Circle`, `Rect`, `Seg`, `Poly`, `Label`                  | The free drawing fallback, in a 160 by 100 box.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   |
| `Board`                                                                 | Turns a visual into the kit's `VisualSpec` and a scene: lays out each part, places every label with a placer that keeps it off things, lines and other labels (never turned, so never upside down), pushes overlapping things apart, tweens marks by id between steps, adds sliders for inputs no thing is bound to, and makes any thing with `grab: 'input'` draggable by sampling where it goes as the input runs from its minimum to its maximum. `frame` is called once per step and input values, never per animation frame. |
| `Board.check()`                                                         | The self check: every step at default and extreme inputs must build, be sound data (`checkVisual`, `checkScene`: unknown ids, kinds and tones with the closest valid name, text too long, points outside a chart), and lay out on a desktop and a phone held sideways with no label left without a free spot and no link running through a thing.                                                                                                                                                                                 |
| `Studio`                                                                | The calm backdrop for boards that are not outdoors: sky light, a pool of light on the floor, stars at night.                                                                                                                                                                                                                                                                                                                                                                                                                      |

`lib/boards/examples.dart` holds three example boards; `test/board_test.dart` renders them full size and as chat cards in both themes.

## How a tutor program uses it

A visual is a spec and a scene function. The scene is a pure function of the view: the part, the time into it, the inputs and the ambient clock. It holds no state, so stepping back, replaying and checking are free.

```dart
final spec = VisualSpec(
  title: 'TCP slow start',
  inputs: [InputSpec('threshold', min: 2, max: 36, initial: 16, step: 1)],
  parts: [for (var i = 0; i < 10; i++) StepPart('Round trip ${i + 1}', seconds: 4.1, replayOnGrab: true)],
);

Widget scene(SceneView v) {
  final t = v.input('threshold');
  return Stack(children: [
    Landscape(horizon: v.layout.contentBottom * .5),
    Sketch([Shape.circle(lane.at(v.partProgress), 9, fill: Fill.solid(v.palette.gold), glow: 8)]),
    SceneText('Round ${v.part + 1}', x: v.layout.width / 2, y: 24, anchor: Alignment.topCenter, role: TextRole.caption),
    Grabbable(id: 'threshold', rule: GrabRule.line(input: 'threshold', from: low, to: high), x: gx, y: yOf(t), hint: 'drag', child: grip),
  ]);
}
```

The host shows it with `VisualCard(controller: SceneController(spec), scene: scene)` in the chat, listens to `controller.events` and sends each event's `toJson()` to the tutor. Before a learner sees a visual, the host renders it once per part and runs `checkLayout` on the stage; any problem goes back to the tutor as text, for example:

```
Layout check found 2 problems:
- Text "runs off the right edge" runs 117 units past the right edge of the stage. Move it left or shorten it.
- Text "dim label" has a contrast of 1.4:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
```

## Tests

`flutter test` in this folder. The goldens in `test/goldens/` show both scenes at night and by day, on a phone held sideways (844 x 390) and a desktop (1280 x 800); `--update-goldens` redraws them. The layout check is tested against deliberately broken samples, and every part of both scenes must pass it in both themes and sizes. The controller and player tests pin the step behaviour of `steps.js`.

## Open questions for dart_eval

The board (above) and `packages/visual_script` answer the first two questions below for data visuals: tutor code returns plain data once per step, and nothing calls back into it per frame. The questions still stand for tutor code that builds widgets directly.

- **The scene function is called every frame.** The kit calls the tutor's `scene(view)` on each tick (about 60 times a second), which in dart_eval means interpreted widget building per frame. The spike measured `frame()` under 1 ms, but whole widget trees may cost more. If it does: rebuild only when the part, inputs or a coarse time step change, and let native widgets (`Sketch` paths with a travel fraction, `Spin`, `Bob`) animate in between.
- **Callbacks into tutor code.** `VisualSpec.partSeconds` and the scene builder are functions the host calls. dart_eval can call interpreted functions from native code, but each needs a bridge wrapper; the rest of the API is constructors with plain values on purpose.
- **Records and patterns.** The two scenes use Dart records and pattern matching (`for (final (i, t) in list.indexed)`). Tutor programs may need a guide note to avoid them until dart_eval supports them.
- **Generics.** No kit constructor takes a generic or a callback except the two above. `List<Shape>` and `Map<String, double>` arguments need typed literals in tutor code (the spike's `List.generate` inference gap).
- **What to bridge.** The bridge surface is: `VisualSpec`, `StepPart`, `InputSpec`, `SceneView` (read only), `StageLayout`, `StagePalette` (read only), `Landscape`, `Sketch`, `Shape`, `Fill`, `SketchPath`, `Place`, `SceneText`, `Grabbable`, `GrabRule`, `Ambient`, `Spin`, `Bob`, plus the plain Flutter widgets the spike already bridged (`Stack`, `Positioned`, `Container`, `Text`).
- **Scene units versus pixels.** Tutor code gets a stage about 600 units tall (about 490 on a phone held sideways) whose width follows the screen (about 1000 units on a desktop window or a phone held sideways, up to 1600 on a wide screen). Models write better layouts against a fixed box; the guide should give these ranges and tell the tutor to place things from `layout.left`, `layout.right` and `contentBottom`, then let the layout check catch the rest.
- **Layout check speed.** It reads the stage's pixels once per check (`toImage`). Its speed is not measured yet, on the desktop or a phone.
