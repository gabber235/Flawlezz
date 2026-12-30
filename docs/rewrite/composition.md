# How a lesson is composed

Engineering plan · 24 December 2026 · Flutter implementation and rollout gates

[Product](../product.md#the-shared-teaching-surface) · [Teaching](../teaching.md) · [Roadmap](README.md#teaching-surface) · [Runnable checks](../../experiments/composition/)

**Keep one editable scene for the lesson.** The learner and the tutor can both change it. Flawlezz owns the running experiment, so changing a view, a voice or an explanation leaves the work in place. The tutor can teach with the scene, improvise a missing capability and then get out of the learner's way.

The product and teaching guides define the experience. This page separates what can be tried in Flutter from the engineering decisions still to test. The existing typed lesson remains the default.

## Try the implementation

### Shared desk design experiment

Open [Shared desk](design/shared-desk.html) in a browser. The four names move the camera around one editable canvas. Try moving the packet sender, writing two replies in Spanish, changing a chord or adding another input to a threshold neuron. Drag from a shelf to place an object. Draw on empty space, right-drag to pan and scroll to zoom. On touchscreens, pan with two fingers and pinch to zoom. The tutor stays readable as the camera moves.

Drag from a socket to connect the laptop to the server and the server to the database. Choose **Send**, then **New take**. Connect the laptop directly to the database and send again. **Wrap up** compares the routes and lets you reopen either take. A take copies the whole desk and has its own undo history. Scribble back and forth across a cable or ink stroke at least four times to remove it. **Undo** restores it. A single tap on a cable toggles its connection.

This standalone study uses local examples and scripted actions. It treats each network machine as a possible relay and returns the reply along the same path. The Spanish example lets you compare writing. The keyboard synthesizes notes locally. The neuron computes a weighted sum with a fixed threshold. Reloading discards edits. The network is also available in Flutter. The browser study has no live tutor, speech or persistent storage.

### Lesson canvas

[LessonStage](../../app/ui/lib/lesson.dart) places the current exchange and its question controls directly on the [lesson canvas](../../app/ui/lib/lesson_canvas.dart). The question and the drawing share the same camera. Dragging the bird changes the position of the writing on that drawing. Fit restores both. Replies, reconnection and review use the lower edge of the same surface on phones and desktops. Notebook opens on request. The sample’s pole and shadows use the same editable strokes and movable labels as a learner drawing. One undo removes the tutor’s initial sketch.

With `FLAWLEZZ_CANVAS_WRITER=1`, a lesson can end a turn with `draw_diagram`. The client validates up to 24 lines and eight captions on a 600 by 320 plane. It applies the diagram as one tutor edit after the current stroke or note finishes. The saved turn number prevents a retry or reconnect from reinstating an undone drawing. New diagrams preserve existing work on a separate drawing. The text fallback contains a description and the question.

An ordinary signed-in lesson can start with a blank sketch. Opening a network from a sketch prepares the requested drawings separately and checks that all of them fit before adding any. An untouched starting page gives way to the first setup. Every version with work keeps its own undo history. Sketches and networks share one local save per lesson. **Add note to reply** copies just the chosen text into the draft. The app sends only the learner’s submitted reply. Sketches, the remaining notes and gestures stay local.

### Flutter workbench

Run `flutter run -d macos` from [app](../../app/README.md) with no server origins and choose **Explore experiments**. Widgetbook has the same five activities under **Screens → Lesson workbench**. These activities use scripted tutor turns. They do not call a model.

- In **[Send a packet](../../app/ui/lib/composition/network/desk.dart)**, try the network comparison above. **Show me** connects the endpoints through an online server and sends a request. It leaves existing shortcuts in place. Each machine can relay packets in this simplified model. The route takes the fewest active links and the reply retraces it. Tap a machine twice to change its power or manage cables. Draw a loop to add a machine or keep the ink. Drag the sender and shelf by their grips. **Fit** brings the tools and the drawing back into view. Tap a cable to disable it temporarily or disconnect it entirely. Write notes directly on the desk. **Test a failure** preserves the working drawing and disables one cable in a copy. **Duplicate** makes an independent copy without introducing a fault. Each drawing uses its own [scene session](../../app/ui/lib/composition/network/take.dart) and undo history. **Wrap up** pulls back from the current viewpoint and compares the routes as they are now, including edits since the last send. The app tries to save drawings to secure storage on this device. Widgetbook resets on exit.
- In **Wire a circuit**, sketch a prediction and turn the dial. Compare the curves at a shared resistance. Choose **Try a target** to find a setting for a given current. Ask for a hint or the calculation, then choose **Check reading**. Rewiring away from the starting loop ends that exercise. You can still explore, listen to the meter and edit the graph.
- In **Drop a ball on a train**, draw a path and drop the ball. Compare the landing with your sketch, then switch viewpoints at the same instant. Try braking and repeat on a ferry. Returning to the train preserves its setup, playhead, sketches and pin.
- In **Revise a sentence**, change “voy” to “fui”, keep the edit and choose **Check my version**. Try telling the same story as “we” with the earlier wording alongside. The script checks the target phrase. **Say it aloud** accepts a typed account or a sample attempt and waits for **Hand over**. It never opens the microphone or assesses the learner’s pronunciation.
- In **Sketch a network**, label the example and send a packet. Remove the shortcut and resend. The tutor checks for any path around the web server, including paths longer than the one the packet took. **Try a backup** asks for a bypass that keeps the tested route intact.

The [Dart session](../../app/ui/lib/composition/engine.dart) implements attributed edits, guarded proposals, gesture previews, memory, undo, moments and checkpoints. Named definition versions must change when behavior changes. A version pin cannot prove two implementations of a function are equivalent. Moments are explicit snapshots. There is no general replay to an arbitrary instant.

With `FLAWLEZZ_NETWORK_DESK=1` on the backend, a lesson tutor can offer the [network desk](../../app/lib/network_lesson.dart). A validated prompt and setup end the turn. Opening the request applies the setup once per turn on this device. Exploration continues the current drawing. The tutor can connect through a server, disable a cable or add an alternate route. The learner can add a short result to the draft for review. The tutor receives no live drawing, notes or gesture stream. Storage is separate for offline work and each site, deployment, account and lesson. A failed read opens temporary work without replacing the saved copy. Retry a transient read or explicitly back up a damaged save before replacing it. The desk holds up to 32 drawings. Checkpoints share 512 KiB for drawings with recent history. A larger drawing can keep its current parts without the undo history. Serialized drawings together have a 2 MiB limit. A full or locked store can refuse a smaller save. The desk warns before leaving with unsaved edits. In a signed-in lesson the drawings are also [saved with the account](../../app/lib/drawing_sync.dart), up to 880 KB with the oldest undo steps left out first. Another device takes over what changed when the lesson opens or the app comes back, never under a pen. A drawing that changed on both devices is kept twice. Live observation remains open.

The [lesson client](../../app/lib/scene_session.dart) can open a circuit beside a live conversation with a build switch. A learner can add a reading to an unsent answer. The circuit has no live tutor tools. The [checkpoint service](../../backend/convex/scenes.ts) keeps the latest 50 saves per lesson and checks ownership, operation ID and expected revision. Circuit uploads target 32 KiB and can grow to 256 KiB for larger live graphs. Long histories shed older undo entries first. The client attempts to keep unsynced work in secure device storage. Recovery requires a fresh ownership check and asks the learner to reconcile a changed remote copy. A locked store or an interruption before the local write completes can still lose work.

The [authoring experiments](../../app/ui/lib/composition/authoring/) use bounded descriptions of approved operations. The older Dart runner has no memory bound and stays disabled. Recipe validation, isolated calculation and candidate review are tested separately from live tutoring. Nothing publishes to a shared catalog or schedules background work. The [comparison harness](../../app/tool/composition_eval/README.md) uses synthetic tasks and scripted replies by default. Keep the existing tutor path until live evidence supports a change.

The [delivery gates](#delivery-order-and-decision-gates) below still apply. In particular, viewport tests do not establish device input latency, simulated checkpoint tests do not establish deployed behavior, and scripted replies do not establish model quality.

For a device measurement, run `flutter run --profile --dart-define=FLAWLEZZ_TRACE_BENCH=true` on the target device. Record the Flutter DevTools timeline while sweeping the dial. Compare **Circuit dial to paint** spans with their `frameBudgetUs` values. Each span starts at the first accepted move in a frame and ends after the mat has painted. Exclude cancelled spans. This measures UI response through paint recording and excludes rasterization and screen presentation.

## Start with one unexpected question

A learner has built a circuit, written a prediction and connected a meter. “Can I hear the current change while I turn this?”

1. The tutor selects the meter the learner indicated. It proposes a tone whose pitch follows that meter, with a stated range. If no suitable mapping exists, it can supply a lesson-local calculation. Flawlezz already knows how to play a tone safely.
2. The learner turns the knob while the proposal is being prepared. Their finger stays on the knob. At release, a live connection can use the latest reading. A sentence about the old reading needs a fresh check.
3. The meter, the graph and the tone all use the same observation. Mute silences the speaker. Remove sound disconnects the tone. Neither alters the circuit, the graph or the prediction.
4. “Why did it jump **there**?” refers to the trial, time, viewpoint and part they indicated. Let them compare that trial with today's work. Returning to the earlier setup is a separate, deliberate action.

A second tutor can reuse the same pitch mapping with a pendulum's speed and a different scale. A language lesson can use it with the duration of a spoken vowel. Duration alone says nothing about whether the vowel was pronounced correctly.

Try the delayed reply in the [interactive check](../../experiments/composition/bench.html) after building it with the [commands below](#what-the-prototypes-established). Compare delivering immediately with turning the knob first. Remove the tone after another edit. The tutor is scripted. The meter and pitch use the same Dart session as the regression checks.

## Three concepts to build around

| Concept     | What it owns                                                                                           | What fails if removed                                                                                                                                                                   |
| ----------- | ------------------------------------------------------------------------------------------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Part**    | A stable identity, an exact definition version and its editable data, including any memory.            | Redrawing a sketch as three servers loses the identity of the server a learner connected incorrectly. Two copies of a timer cannot remember different times.                            |
| **Reading** | A named, typed observation of a part at one moment. An input can hold a literal or refer to a reading. | Copying the number into a graph makes it stale. Reading a whole component at once can report a false cycle. Treating every number alike lets a tone calibrated for amperes follow ohms. |
| **Change**  | One attributed, conditional edit to any number of parts. It succeeds or fails together.                | A half-applied edit can leave a wire without a target. A bare snapshot cannot say who solved the problem or which later work to keep on undo.                                           |

These are roles with distinct guarantees. A reading can be computed without saving it. A change can be applied without keeping an event log forever. A part can be an entire document, solver or sketch. Give something its own identity when someone must be able to refer to it or change it independently.

**A definition is reusable behavior.** It declares editable inputs and named observations with types and units where relevant. Ordinary pure functions compute observations. A stateful definition can also reduce its previous state and ordered inputs to a new state. A saved part names its definition and carries its own state. A reference to a past reading also carries its moment. An unqualified reference follows the live reading. The same contract serves built-in, shared and lesson-local behavior. Their execution privileges differ.

**A connection is usually a reference.** There is no separate editable graph of dependencies. A physical wire that a learner can cut, move or point to is itself a part. Its endpoints are references. A tone that reads a meter just needs an input. Similarly, a clock is an input, a template creates parts, and an explanation can point at them. None requires a new scene primitive.

### Example of a small edit

The tutor can ask to add the following part. The host supplies identity, authority, causal checks and delivery timing. This is illustrative data from the [Dart experiment](../../experiments/composition/probe.dart), not a frozen wire format.

```json
{
	"tone": {
		"kind": "pitch@1",
		"input": { "ref": "meter.amps" },
		"high": { "value": 4, "unit": "A" }
	}
}
```

The example maps 0–4 A to 220–660 Hz and clamps beyond that range. Tell the learner where the mapping saturates. Zero and an unavailable reading are different. An unavailable reading silences the dependent tone and explains why. A graph may keep its previous samples and show a gap.

## How a running scene works

### Read one coherent state

The local session owns writes. For each preview or committed state, resolve references lazily, cache each named result once and discard that cache when the state changes. Freeze both inputs and results. Every name has one owner. A result can be text, a collection, geometry, a measurement, a reference to authorized media or an explicit problem. A result cannot mutate another part or directly operate the device.

A lamp can publish resistance from its setting and brightness from current. The solver reads resistance to compute current. Following the names terminates even though following just the lamp and solver identities appears circular. Check every reference, including a direct alias, for a real instantaneous loop along the active read path. Keep simultaneous constraints such as Kirchhoff's laws inside a solver with explicit member references. A caption with a field named “volts” must never become a battery.

Let learners make meaningful mistakes. A disconnected wire can remain on the desk. A model that cannot handle a short circuit must say so and leave the setup editable. Confine the problem to affected outputs. Validate structure, permissions and resource limits for every actor. Stage generated edits privately and reject new broken references, mismatched units and unsupported calculations before publishing. An annotation on an already broken setup can proceed if it adds no new problem. A deliberately faulty exercise still uses a valid model of the fault.

### Change without taking over

- **During a gesture** render a local preview against the last committed scene. Keep the touched geometry stable. Defer tutor changes that could disrupt it. Start with deferring visible scene edits during any drag. Release commits one gesture, cancellation discards it. Keep meaningful samples when the path itself is evidence, such as a drawn stroke.
- **Before asking a model** capture the lesson, current turn, base revision, intended target and the actual observations sent, including their transitive sources. Track structural queries too, including absence and membership. If the context cannot be narrowed safely, guard the entire revision. The host derives this scope. The model cannot waive it.
- **At delivery** recheck ownership, live turn, held targets, changed assumptions and every write against the current scene. Apply this to replies by the same tutor too. A pure live binding needs the referenced identity and compatible contract. A factual claim about its value also needs the value's dependencies, including simulation time when relevant. Re-evaluate the proposal against current state. Drop or replan stale speech together with its edit. Never move a late hint onto a newly solved problem.
- **On commit** record an operation ID, author, base, resulting revision, touched identities, ordered input and enough prior data to undo. Distinguish learner work from tutor assistance. Deduplicate retries. Use fresh IDs after deletion. Track identity, editable settings and advancing memory independently. Turning a knob changes its setting. Running a queue changes the stock without changing its rate. Deleting and recreating a meter invalidates even a live reference. Start with one revision per independently edited group.

### Time, history and speech

Pure observation never advances time. A host clock and committed actions feed deterministic transitions in order. A solver owns its integration method and substeps. A failed transition stops only the affected behavior and its dependents. On resume use saved memory, then any explicit initial value on a new part, then its definition’s default. Sample a graph when its chosen input arrives, even if several inputs share a display frame. Keep drawing frequency independent of simulation time. Store state at checkpoints, including pending solver memory, logical time, seeds and the last consumed input index. Record external observations where permitted. Never replay a microphone request, payment, model call or speaker effect to reconstruct a moment.

| Learner intent      | Behavior                                                                                                                                                                                                                                           |
| ------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Undo my edit        | Apply a checked inverse now. Restore the earlier author and value, including any previous mistake, but advance the revision so old proposals stay stale. Preserve elapsed time. If later work depends on the edit, keep it and offer a comparison. |
| Look at that moment | Read an immutable checkpoint plus the ordered suffix up to that instant. Include viewpoint, target and part-local anchor. Use a source revision and text range for a passage. Keep the live scene untouched.                                       |
| Go back there       | Save today's state first. Restore the selected configuration and remembered state as a new revision. Invalidate pending proposals and leave a way back.                                                                                            |

Do not silently recalculate a different past on undo. If the learner wants to see what would have happened without braking, start another trial from the earlier setup. General replay with arbitrary edits omitted is out of the first build.

Keep conversation control in the host. A tutor reply can stage small changes alongside the corresponding text or spoken phrase. Deliver each only when reached and still valid. Interrupting stops audio locally, cancels remaining actions and invalidates outstanding helper results. Keep delivered work visible. Record which help reached the learner. A pause in deliberate reasoning never hands over the turn. A request to change a diagram can be fulfilled while the learner continues speaking. Keep original audio subject to consent. A transcript cannot establish pronunciation.

### Presentation is shared across subjects

The definition supplies meaning and physical constraints. Flutter owns the visual language, focus order, typography, spacing, motion, audio limits, accessibility and hit testing. Keep a beam rigid against its pivot while moving the label around it. Preserve identity through changes of viewpoint. Keep the learner's sketch recognizable, including errors. Avoid moving the question out of view or covering what it refers to. Give the same information in words when movement or audio is disabled.

Use the same surface for slides, text, editors and speech. Attach an annotation to the relevant source revision and passage, then project it into the current layout. A spoken exercise can have no drawing at all. Finish a lesson by acting on what the learner actually made. Do not infer mastery from an interaction or require a final reflection.

## Improvisation and the shared collection

Use the smallest change that serves the request. Try a direct edit, then a composition of available parts. If something is missing, let the tutor create new local behavior. A helper may propose exactly the same kinds of changes as the tutor. It receives only the necessary context and has no independent authority to publish, speak or grade.

For the first implementation, separate trusted native device functions from generated calculations. Run generated calculations through a bounded interpreter outside the UI isolate, with data-only inputs and validated outputs. Start by testing the existing restricted Dart runner against this contract. Do not ship it on the strength of its loop guard. Require bounded execution, memory and output size, cancellation, no ambient file, network, microphone or device access, and recovery to the last usable scene. Disable generated execution if isolation cannot be demonstrated. Keep direct edits available. No custom formula language is required by the design.

A background agent can invent a reusable capability, including new simulation rules. It can also generalize a useful local experiment. Give it a generic task independent of private lesson records. Verify units, known results, long runs, unfamiliar combinations, previous lessons and accessible rendering before publishing. Review new device privileges separately. Keep catalog names and search aliases separate from immutable definition versions. Retain the exact dependency bundle for a saved scene. If unavailable, offer a clearly marked read-only record where possible. Never silently substitute new semantics. Test migrations on copies. Keep curation independent of learner budgets and logging choices.

## Delivery order and decision gates

1. **One local Flutter workbench.** Build a small pure Dart session and a Widgetbook scene with a scripted tutor. Use a circuit, learner prediction, meter, independently written graph and optional tone. Allow rewiring, a broken setup, removal of sound after further edits and a late reply during a drag. Pass if the learner retains control, readings agree, an unsupported setup stays editable, and changing a definition needs no change to the session. Check both themes, keyboard, reduced motion and mute. Measure input to paint on desktop and a phone against each display's frame interval.
2. **Prove transfer before expanding the catalog.** Apply the same contract to the [train study](design/lesson-conversation.html), a corrected sentence with a spoken attempt, and a learner-drawn network. Include an unanticipated connection and a pinned moment after resize. Verify the learner can interrupt halfway through an explanation and receive no later action. If subject-specific logic leaks into the host, revisit the boundary before adding more parts.
3. **Prove safe invention.** Give an isolated author only the published contract and have it introduce new behavior without changing the app. Exercise timeout, malformed output, unavailable versions and unsupported science. Check a long physical trajectory against an independent reference. Test a new solver separately from a new device capability. Until these pass, keep this path experimental.
4. **Connect one real lesson behind a reversible switch.** The [current session](../../app/lib/lesson_session.dart) builds a [stage](../../app/ui/lib/lesson.dart) from exchanges. Keep the scene alive across exchanges. Preserve existing lessons and the typed path. Save private checkpoints beside lessons with owner checks, idempotent append and expected revision. Start with one active editor. On a device conflict preserve the local draft and request reconciliation. Test reconnect, duplicate delivery, interrupted save and resuming after catalog changes. Roll back by disabling new scene creation while keeping saved work readable.
5. **Choose the model path by evidence.** Run the [direct versus hybrid comparison](README.md#composition-latency--proposed-experiment) with identical tasks and tools. Start with DeepSeek V4.1 Flash as the optional helper. Compare first useful response, first correct interactive result, slow turns, retries, cost, preservation of learner work and teaching quality. Count abandoned or incorrect scenes as failures. Keep direct composition as the default until delegation wins on real tasks without a quality regression.
6. **Automate curation last.** Test an extension, a new capability and a merge against retained lessons before scheduled publication. Measure successful new combinations and removals of duplicates. Keep access independent of contributions. The system can improve shared parts while the learner is away without planning their next lesson.

## What the prototypes established

Local design checks on 24 December 2026 used scripted actions. These findings justify the structure of the first implementation. They do not measure production latency, visual quality, security or learning outcomes.

- Fable's repeated evaluation gave 6 for an eight-link chain that should give 8. Opus reproduced it. In the revised evaluator, reading by name resolves a 200-link chain and recognizes real loops. No authored evaluation order or second graph is needed.
- Opus's formula prototype supported feedback through prior state. Fable's longer run exposed a pendulum growing from 0.5 radians to over 200 radians in a minute. Put numerical integration inside the domain behavior. Both authors withdrew their original general evaluation strategies.
- Astra reproduced stale same-tutor writes and deletion of a corrected sentence in both designs. It also exposed a mutable cached list in the first Dart revision. The revised probe freezes results, checks read and write versions and rejects inverses that would orphan a later addition.
- Neon's interruption and restoration tests showed why a historical point needs its viewpoint, an interrupted turn needs cancellation and a saved experiment needs its original behavior. These are host responsibilities. They do not add types of scene part.
- The first Dart prototype rejected too much with a single revision check. The revised test accepts a delayed binding after an unrelated text change and drops a stale hint after a knob change, even after undo. The closing review caught overbroad guards on live readings and a second undo blocked by the first. The revised checks distinguish live bindings from claims, separate settings from advancing memory and restore edit ownership independently of revision. A separate queue experiment distinguishes undo, revisit and counterfactual replay.

Run from the repository root with the Dart SDK.

```sh
dart analyze experiments/composition
dart experiments/composition/probe.dart
dart experiments/composition/time.dart
```

To try the interactive check, build in a temporary directory and open its `bench.html` in a browser. Sound requires a click and Web Audio support.

```sh
out=$(mktemp -d)
cp experiments/composition/bench.html "$out/"
dart compile js -O2 --no-source-maps experiments/composition/bench.dart -o "$out/bench.js"
printf '%s\n' "$out/bench.html"
```

The [composition probe](../../experiments/composition/probe.dart) uses trusted functions, illustrative JSON, a simple parallel circuit and pitch values. The [time probe](../../experiments/composition/time.dart) compares 12,000 synthetic changes with restoration from a checkpoint and 100 remaining inputs. The probes exercise a single local writer with scripted requests. The caller supplies the observation paths, bindings and turn boundaries. The time experiment runs separately from scene editing. The prototypes omit production schema validation, persistent storage, audio capture, generated code isolation and real model calls. Use them as regression examples. Build the production implementation separately.
