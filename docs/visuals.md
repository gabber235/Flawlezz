# Visuals

> This describes the first Flawlezz app, last released as [v0.3.1](https://github.com/gabber235/Flawlezz/tree/v0.3.1). Its code is no longer on `main`. See [the rewrite](rewrite/README.md) for the current app.

Interactive visuals help far more than one-way teaching. Background research and the checklist for a teaching widget are in [research/interactive-visuals.md](research/interactive-visuals.md).

## What we want

- **Show, don't list.** A structure or something that changes over time is a visual by default. Text is for one-line facts. Expect several visuals per lesson.
- **High quality while the model does very little.** The tool makes visuals cheap, so the tutor makes more of them.
- **A brush, not a hammer.** Common paths are reusable, but the tutor keeps creative freedom and paints what the moment needs. The rough edges a model tends to forget are handled by default.
- **Every changing number shows the rule behind it.**
- **Lock before stepping:** predicting before anything moves works well, if the prompt holds everything needed to answer.
- **The tutor can show, hide and bring back** a visual, and reuse an earlier one.

## The visual kit

The app's kit is `screen/src/visual/kit.js`, framed by `screen/src/visual/frame.ts`. It grew from the prototype in `spikes/visual-kit/`, whose [README](../spikes/visual-kit/README.md) still explains the idea. The tutor writes a scene (state, step, draw). The kit owns controls, captions, rules, motion and theming.

Worth keeping in any version:

- Starts paused. Step, back, play, reset, keyboard control, slow default speed.
- Named phases, a scrubber, parameter controls, and history for traces.
- Motion from the twelve principles of animation: honest easing for data, follow-through for objects, staggered entrances, faster exits, squash on what changed, arcs, marching flow, and staging that dims everything except the focus.
- Reduced motion turns it all into instant changes.
- Composable brushes (chip, node, arrow, callout, bar, queue, plot) built only from primitives.
- A colour palette with fixed meaning: main actor, delivered, waiting, lost, second actor. Light and dark variants.
- Lexend, chosen for reading ease.

The first learner takes pride in the design and animation of these visuals. Keep that quality.

## Running generated visuals safely

Visuals are model-written code. Run them in a sandboxed iframe with no access to the app, the same idea as MCP Apps. The Tauri trial confirmed this works: origin `null`, engine requests and local storage blocked.

## Known gaps

- **Charts in Apple's web engine:** the axes and line of `plot` were missing in the Mac and iPad app screenshots. Cause unknown, and the kit had only been tested in Chrome. Check this first, because the application runs in that engine.
- White band around the sandboxed frame in the Mac app.
- Build output has no doctype.
- The font loads from Google. Bundle it for offline use.
- No way to preview a chosen frame, or to check automatically for errors and overlaps on each frame.
- Labels crowd on narrow bars.
- Nothing checks that a predict prompt can be answered.
- Phone text is small. `ctx.narrow` exists but is not tuned.
