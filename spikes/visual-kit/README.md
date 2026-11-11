# Visual kit

A brush, not a template. The kit owns everything a teaching widget must always get right; you own what the picture shows. Draw whatever the moment calls for: a sky with moving satellites, a packet's journey, a clock, a split screen comparing two senders, a custom gadget. The brushes below are shortcuts, not the menu. If none fits, compose primitives into your own helper function and use that.

## What the kit already does (do not rebuild it)

- Starts paused on frame 0 with your start caption; step, back, play, reset; slow default speed (0.5x) with 0.25x and 1x; arrow keys and space.
- Optional predict gate: the learner writes a prediction before anything moves; it stays pinned above the picture.
- Caption line per step (`caption`), shown under the picture and read by screen readers.
- Rule lines per step (`rules`), monospace, with lines that changed since the last step highlighted. Every changing number on screen should have its rule here.
- Phase chips (`phases`) that light up as the learner moves through them.
- Parameter controls: an option list becomes segmented buttons, a `min`/`max` becomes a slider. Changing a parameter mid-run applies from the current step on, so "switch the link to 150 now" works.
- Full history: `ctx.series(fn)` gives a value for every frame so far, for traces.
- A scrubber with dots per step; phases show as segments on it and as a named row below it. Speeds are "Very slow", "Slow" (default) and "Normal".
- Motion, from the twelve principles of animation, so you never write an animation by hand:
  - Data moves honestly: bars, plots and sizes ease smoothly with no overshoot, so a value never looks bigger than it is.
  - Objects move with follow-through: groups and chips overshoot a little when stepping. While playing, motion turns near-linear so continuous movement stays smooth.
  - Entrances are staggered: new lines draw themselves, new objects pop in. Exits are faster than entrances.
  - `changed: true` gives a squash-and-stretch pulse. Use it on the one thing that changed.
  - `arc: 40` on a group or chip makes it travel on a curve instead of a straight line.
  - `flow: true` on an arrow or path makes its dashes march in the direction of travel.
  - Staging: a step that returns `focus: ["key", ...]` dims every top-level element not listed, so the eye goes where the caption points.
  - Everything collapses to instant changes under reduced motion.
- Elements are matched by key, so give a moving thing the same key every frame; that is what makes it glide instead of blink.
- The Lexend typeface (built for reading ease), a palette with a light and a dark variant picked from the host background, text halos over lines, a minimum on-screen text size, nodes that grow to fit their label, stable layout on resize.

## Scene

```js
Kit.scene({
  title: "Grant reset at 12:00:27",
  size: [640, 300],                 // viewBox units; the widget scales to its container
  phases: ["Raised grant", "Reset", "Queue builds"],          // optional
  params: { app: { label: "App makes per frame", options: [12, 15, 20], value: 15, unit: "KB" } },
  predict: "How big is the queue 6 frames after the reset?",  // optional gate
  init: (p) => ({ frame: 0, queue: 0 }),                      // state at frame 0
  start: { caption: "What the learner sees first.", phase: "Raised grant" },
  step(s, p, i) {                    // mutate s into frame i; return null to end
    s.frame += 1;
    return { caption: "...", phase: "...", rules: [Kit.rule("queue", "20 + 15 - 10", 25, "KB")] };
  },
  draw(d, s, ctx) { /* draw frame s; see below */ },
});
```

- No `step`: a figure. Add `params` and it becomes an explorable that redraws on every change; give rules with `rules: (s, p) => [...]`.
- Number frames so the learner can count them: frame 1 is the first frame after the event, and say so in the caption.
- A step may also return `focus: [keys]` (staging, see above).
- Options: `stepMs` (default 1100 at 1x), `maxSteps` (default 60), `speed` (default 0.5), `theme` ("light" or "dark"; detected by default), `mount` (selector; default: right after the script tag).

`ctx`: `i` (frame index), `p` (params for this frame), `prev` (previous state or null), `frames`, `series(fn)`, `changed(fn)` (true when `fn(state)` differs from the previous frame; pass it as `changed:` to pulse that element), `narrow` (true on a phone width; stack the layout vertically when set), `W`, `H`, `color`, `fmt`, `rule`.

## Drawing: `d`

Every call takes a key that is unique within its group. Same key next frame = same element, animated to its new place.

Primitives:
- `d.rect(key, {x, y, w, h, r, fill, stroke, strokeWidth, opacity, dashed, changed, title})`
- `d.circle(key, {x, y, r, ...paint})`
- `d.path(key, {d, ...paint})` and `d.line(key, {from:[x,y], to:[x,y], ...paint})`
- `d.text(key, {x, y, text, size, color, anchor:"start|middle|end", weight, mono, rotate, changed})`; `\n` makes lines
- `d.group(key, {x, y, rotate, scale, opacity, arc, ease}, (g) => { ... })`: draw inside with its own keys; move or rotate the whole thing at once. `ease: "data"` turns off the overshoot for groups that stand for a value.
- `d.raw(key, tag, attrs)` for any other SVG element; `d.html(key, {x, y, w, h, html})` for HTML inside the picture

Paint options on every primitive: `fill`, `stroke`, `strokeWidth`, `opacity`, `dashed`, `flow`, `changed`, `title` (hover text).

Brushes (made only from the primitives; copy their pattern for your own):
- `d.chip(key, {x, y, w, h, color, label, sub, solid, lip, arc})`: the house style for any object (a packet, a frame, a dish): a tinted face on a darker lip, like a token on a table. `solid: true` fills it with the colour.
- `d.node(key, {x, y, w, h, label, sub, color, shape:"pill"})`: a chip sized for a labelled place in a diagram; grows to fit its text
- `d.arrow(key, {from, to, label, color, curve, dashed, width, trimStart, trimEnd})`
- `d.badge(key, {x, y, text, color})`, `d.callout(key, {at:[x,y], dx, dy, text})`: a label next to the thing that changed
- `d.bar(key, {x, y, w, h, value, max, unit, label, vertical, changed})`: fixed max so the scale never jumps
- `d.queue(key, {x, y, w, h, capacity, items:[{id, color, label}], front:"right"|"left", label})`: items keep their id, so they slide forward
- `d.plot(key, {x, y, w, h, xMax, yMax, series:[{name, values, unit, color, step}], marks:[{x, label}], yLabel, xLabel})`: fixed axes, the line grows, its current value sits at its tip instead of a legend

Colours carry meaning; keep it consistent across a lesson:
- `d.color.iris`: the main object or actor (alias `accent`)
- `d.color.teal`: delivered, flowing, fine (alias `good`)
- `d.color.saffron`: waiting, queued, the thing that changed (alias `warn`)
- `d.color.rose`: lost, dropped, wrong (alias `bad`)
- `d.color.sky`: a second actor
- `d.color.fg`, `.muted`, `.border`, `.neutral`, `.stage`, `.card` for ink and surfaces; `d.color.c[0..5]` for series
- `d.tint(color, 20)` mixes a colour into the surface; `d.shade(color)` gives the darker lip.
Never hard-code hex colours; the palette switches with the theme.

Helpers: `Kit.fmt(15000, "B")` gives "15 KB"; `Kit.rule("RTT", "35 + 15", 50, "ms")` gives "RTT = 35 + 15 = 50 ms".

## Your own parts

Write a function that takes `d` and draws inside a group. It composes like a brush:

```js
function satellite(d, key, x, y, active) {
  d.group(key, { x, y, arc: 20 }, (g) => {
    g.rect("panelL", { x: -22, y: -5, w: 14, h: 10, fill: g.color.c[0] });
    g.rect("panelR", { x: 8, y: -5, w: 14, h: 10, fill: g.color.c[0] });
    g.circle("body", { x: 0, y: 0, r: 6, fill: active ? g.color.fg : g.color.muted });
  });
}
```

See `scenes/` for three different kinds: a step-through (`grant-reset.js`), an explorable figure (`path.js`), and a freeform animation with custom parts and no built-in chart (`sky.js`).

## Still yours to get right

- One idea per widget; nothing on screen the learner does not need.
- One changing variable per control.
- A caption for every step that says what just happened, in plain words.
- Labels next to what they name; no legends.
- Readable units (KB, not 15000 bytes).

## Build

`bun spikes/visual-kit/build.ts scene.js > out.html` inlines the minified kit and the scene into one self-contained snippet.
