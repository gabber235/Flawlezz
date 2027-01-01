# Flawlezz 2

[Product decisions](../product.md) · [Teaching decisions](../teaching.md) · [Dated verification results](status.md)

The Flutter app and hosted Convex backend replaced the first app on `main` on 22 December 2026. The original Mac and phone app is available at [v0.3.1](https://github.com/gabber235/Flawlezz/tree/v0.3.1).

## Product

The [product guide](../product.md) owns the learner experience, scope and navigation. The [teaching guide](../teaching.md) owns lesson behavior, assessment, listening and closure. Those decisions take precedence over earlier plans, experiments and mockups. Update the relevant guide in place when a decision changes. Keep measurements with their original conditions.

## Implementation and gaps

This comparison reflects the code on 25 December 2026. See the [app](../../app/README.md) and [backend](../../backend/README.md) for implementation details. The [deployment checks](status.md) cover an earlier build.

| Area             | In the current implementation                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  | Still to build or validate                                                                                                                                                                                          |
| ---------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Tutor and Lesson | [Home](../../backend/convex/home.ts) passes a negotiated proposal into a lesson. The [canvas](../../app/ui/lib/lesson_canvas.dart) keeps sketches and network drawings open through typed exchanges, notebook review and reconnects.                                                                                                                                                                                                                                                                                                                                                                                                                                                           | Bring further activities onto that surface and compose a personalized ending.                                                                                                                                       |
| Materials        | A message can carry up to ten [pictures](../../app/lib/picture.dart) and [whole documents](../../app/lib/documents.dart), which the Library keeps with the original PDF. The tutor [decides itself](../../backend/convex/documentTools.ts) whether to skim, search, read, [look at pages](../../backend/convex/pageDrawing.ts) or [index](../../backend/convex/documentIndex.ts) them. [Study this](../../backend/convex/materials.ts) starts a lesson from one of them. Up to three pasted texts per lesson go along in full. On request the tutor [searches](../../backend/convex/sources.ts) the [whole web](../../backend/convex/web.ts), Wikipedia and Crossref, and cites what it found. | Keep a pasted text added during a lesson in context however long it gets, as the opening one is. Let the tutor look at slides and the pictures in Word files. Reconcile evidence from several sources with the map. |
| Knowledge        | [Ideas](../../backend/convex/ideas.ts) use a normalized name per learner and an FSRS card. The [profile](../../backend/convex/profile.ts) holds a goal and date.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               | Keep independent goals and evidence of application, context and assistance across renames, merges and splits. A recall estimate alone cannot establish transfer.                                                    |
| Voice            | Fluid Speech Pro transcribes speech locally across languages, on [macOS 15+](../../app/macos/Runner/FluidSpeech.swift), [Windows and Linux](../../app/lib/device_speech_local.dart). [Home and lessons](../../app/ui/lib/voice.dart) support editable dictation and automatic voice selection for read-aloud. Only the edited text is submitted, on explicit handover.                                                                                                                                                                                                                                                                                                                         | Add original audio for compatible models, pronunciation practice, other platforms and activity-specific handover. Test with actual learners and microphones.                                                        |

## Teaching surface

**Implementation plan.** Follow [How a lesson is composed](composition.md) for the recommended architecture, cross-review findings, runnable experiments and rollout. Keep one editable scene with identified parts, named readings and attributed changes. Try the five [Flutter activities](composition.md#try-the-implementation) offline or open the circuit inside a typed lesson with the opt-in build flag. Live tutor edits and shared publication remain gated. The current file format, scripting language and step model are all replaceable.

**Existing experiments.** The [visual kit](../../packages/visual_kit/README.md) provides diagrams, plots, timelines, drawing, light and dark scenes, direct manipulation, motion and layout checks. The [script runner](../../packages/visual_script/README.md) runs restricted Dart that returns scene data. The [board](../../packages/visual_kit/lib/src/board/board.dart) caches scenes by step and inputs. Flutter draws and animates them. The [controller](../../packages/visual_kit/lib/src/steps/controller.dart) drives playback, accepts input changes and reports interactions such as the values before and after a drag.

**What that leaves open.** Changing a declared input can reuse the same program. Adding an unplanned object, preserving a learner's edits through a scene change and returning from an earlier moment require more design. The current [tutor tools](../../backend/convex/tools.ts) do not yet drive this kit in a live lesson. The [Widgetbook lesson](../../widgetbook/lib/lesson_concepts/state_blend.dart) and [visual studies](design/) are prototypes.

**Design target.** [Shared desk](design/shared-desk.html) illustrates the [agreed direction for lessons](../product.md#the-shared-teaching-surface). Keep the tutor readable while the learner moves around one canvas. Allow both people to add objects, try an unexpected connection and compare earlier work at the end. The prototype’s shelf layout, gestures and labels remain exploratory.

**Flutter implementation.** Ordinary lessons and the offline shadows sample open directly on the canvas. The learner can draw, move notes, compare attempts and answer on the same surface. A signed-in lesson keeps drawings on the device and [with the account](../../app/lib/drawing_sync.dart), so they follow the learner to another device. The [diagram and network tools](composition.md#lesson-canvas) are enabled on EU development. They can draw a labeled diagram or offer a packet-routing exercise. The learner can also start a network from the drawing menu. The separate offline packet activity is still available under **Explore experiments**.

**Conversation reference.** [Conversation in Scene](design/lesson-conversation.html) explores how a tutor responds when the learner points at a particular moment. The [three-layout comparison](design/lesson-surfaces.html) records the earlier alternatives.

Try typing “I think it goes straight down”, then drop the ball. Point at a moment and ask “What’s happening here?” Ask about braking, then undo the change. Try another example to take the experiment onto a ferry. Check whether the words, gestures and changes to the scene make the tutor's interpretation clear.

These local prototypes make no model calls. The train study matches a small set of phrases to scripted responses. Voice input is an editable demonstration with no microphone access. Read aloud depends on a local English browser voice. The ball keeps its horizontal speed under constant gravity with no drag. Playback is slowed down. The scrubber shows simulated time. Each viewpoint keeps its own prediction. History lasts only while this page stays open.

### Composition latency · proposed experiment

Compare two approaches with the same Flawlezz tools and the same teaching tasks. In one, the primary tutor composes everything directly. In the hybrid, it can also delegate a new composition to a fast model with a short brief. In both, the tutor decides what to teach, what to preserve and what the learner should discover. Keep ordinary changes available directly to the tutor.

Test how much Flawlezz can handle from a compact description of objects, relationships and allowed actions. For example, the [lever attempt](../../packages/visual_script/eval/runs/lib-5/lever/attempt-1.dart) used a diagram link as a plank. The [layout engine](../../packages/visual_kit/lib/src/board/resolve.dart) routes links around obstacles, so the [result](../../packages/visual_script/eval/runs/lib-5/lever/result.json) passed checks with a curved line missing its pivot. Try a rigid beam with a sliding support. Keep the beam touching the support at every position, let labels move out of the way and derive the illustration and force readout from the same state. Include an unfamiliar task that requires combining parts in a new way.

Measure three kinds of work separately.

1. **Direct manipulation.** Scrub time, sketch a prediction or switch viewpoint locally. Measure input to visible change while another scene is being prepared.
2. **Change an existing experiment.** If the simulation supports braking, let the tutor set the brake time and mark the original release point with a short command. Check that the learner's drawing and original trial survive.
3. **Compose something new.** Ask for a situation the scene cannot already simulate. Test whether a helper can start while the tutor continues the exchange and whether the brief costs as much time as composing directly.

For the hybrid, try [DeepSeek V4.1 Flash 1214](https://openrouter.ai/deepseek/deepseek-v4.1-flash-1214) first as the composition helper. The hypothesis is that better composition on the first attempt can save more time than faster generation. Treat 700 output tokens per second as a reference point. Recheck routes and prices before testing. Record actual provider, time to first token and generation speed separately.

For tutor requests, time both the first useful response and the first correct, interactive result from the learner's handover. Include the handoff between models, validation and retries. Compare typical and slow turns, total cost, visual quality and teaching accuracy. Change direction mid-request and check that stale work stays off screen. Test the [closing moment](../teaching.md#closing-a-lesson) separately, including a slow or unavailable model.

### Maintaining the shared collection

The [product decision](../product.md#a-shared-collection-that-keeps-improving) calls for ongoing automatic curation. The [offline builder](../../packages/visual_script/eval/build_library.dart) already plans from subject areas, draws candidates and repairs failures. The [checker](../../packages/visual_script/eval/library_check_test.dart) checks an example and judges its final frame in light and dark. On 24 December 2026 the [collection](../../packages/visual_script/library/entries/) held 51 illustrated subjects and three layouts. These tools run on demand. Scheduled review, merging and distribution to live lessons remain to be built.

**Proposed approach.** Give background agents time to try likely teaching tasks against the existing collection before making new parts. Distinguish a missing search term from a missing behavior or a genuinely missing subject. Test improvements in several contexts, including older examples and unfamiliar combinations. Check factual accuracy, interaction across the range of inputs and visual quality. Track how many tasks the tutor can compose well on its first try. A successful review can reduce the number of entries.

For example, the [mouth illustration](../../packages/visual_script/library/entries/mouth-articulation-section.json) exposes tongue height, frontness and velum position. Add lip rounding and test whether a learner can compare /i/ and /y/ while holding the tongue position steady. Check that the existing tongue and nasal airflow demonstrations still work.

**Proposed test for a new capability.** Give a background agent the task of creating a simple DC circuit simulator. Keep the lesson itself out of its brief. Have the tutor use the result for a demonstration and a fault diagnosis. Then let a learner rewire the circuit, attach a meter and plot its readings using an independently built graph. The tutor should be able to refer to the exact change the learner made without taking over or revealing the fault.

Check the readings against known circuits, including an open switch. Verify that an unsupported setup is explained, a mistake can be undone and a saved experiment survives an update. Record where a developer had to change the app to support this capability. Follow the [isolation and publication plan](composition.md#improvisation-and-the-shared-collection).

**Test improvisation in the same scene.** With no existing way to hear a measurement, have the learner ask “Can I hear the current change while I turn this?” Let the tutor map the meter reading to pitch, explain the mapping and keep the meter visible. Verify that the learner can adjust resistance, mute the tone and remove the experiment without losing the circuit. Separately, give a background agent a generic brief to turn changing measurements into sound. Try the result with a different quantity, such as a pendulum's speed, before considering it for the shared collection.

**Compatibility.** Pin the exact definitions used by a saved experiment. The [file format notes](../../packages/visual_script/library/README.md#curating) suggest redirects, but the [reader](../../packages/visual_kit/lib/src/library/entry.dart) requires a complete subject or layout. Test restoration before retiring an identifier. Decide separately which signals from live lessons, if any, can inform curation, how publication is reviewed and how background work is funded. The initial coverage experiments can use synthetic tasks without access to learner records.

### Design references

Use illustrated scenes with depth, light and quiet ambient motion. Give learners direct control of objects when possible. The kit includes a day and night palette, themed settings and a standard player for stepped visuals. The early lesson studies combined a stage, a voice strip and a pull-out notebook with stills and findings. Keep these available for comparison as the surface evolves.

The rewrite retired the Tauri shell, Mac phone pairing and the old code workspace VM. A lesson that needs an editor or writing area can use a tool on the shared surface. The execution environment for such tools remains open.

## Platform and backend

- **Flutter** for iOS, Android, macOS, Windows, Linux and the browser. **Widgetbook** catalogues every widget, and a design round there comes before any screen.
- **Hearing the learner:** the tutor model gets the audio itself on handover when it can (GPT 6.3 Astra). Live transcription runs on the device in installed apps and through an online service in the browser. Both are built: on macOS, Windows and Linux, and in the browser. iPhone and Android have no live transcription yet.
- **Convex** with its Agent component and other components. **dartvex** is the Flutter client; convex_flutter is the fallback.
- Learners can bring a personal key or redeem an invite for hosted credit. Hosted credit can be a one-time trial or a recurring weekly allowance. No payments or subscription logins.
- **Operations through a project MCP server** (invites, trials, budgets, usage, logs), not an admin view.
- Explain logging when the learner makes the choice. Keep the opt-out available in settings. Retaining raw audio requires separate opt-in, even when the learner uses native audio for a turn.
- Planned storage policy for saved materials keeps extracted text and removes original files 30 days after last use, with a soft cap per person. For now originals stay until the learner deletes the document. A one-off inspection should not create a saved source, but for now every document sent in a message does.
- **Self-hosting** is possible in theory, never a priority.

## Phase 1 decisions

- **Backend:** Convex Cloud.
- **Own keys** are stored encrypted on the server and never sent back to any app; the backend makes every model call.
- **Sign in:** Better Auth with Apple, Google and a 6 digit email code. Sign in comes first, then connecting a model; no guest accounts.
- **Providers:** Anthropic, OpenAI, Google and OpenRouter. The hosted trial model is chosen by the evals, starting with Claude Sonnet 5.5.
- **Logs:** recent weeks live in Convex; a nightly job archives older ones to Cloudflare R2. Kept until the account is deleted.
- **Notes recall:** before each learner message a word search and an exact meaning search (multilingual embedding, bge-m3 or similar) find candidate notes, fused by rank; a cheap judge keeps at most 3, placed after the message and not repeated while still in context. A short profile (goal, exam date) stays in the prompt, and the tutor can call a `recall` tool. Based on earlier research: notes placed after the message beat notes in the prompt (18 of 19 against 15 of 19), approximate vector search missed most true matches, and changing the start of the prompt breaks the cache.
- FSRS estimates recall from the tutor’s grades (again, hard, good, easy). See [evidence and memory](../teaching.md#evidence-and-memory) for the broader goal.
- The [tutor evaluation](../../backend/README.md#evals) uses simulated learners and two independent judges. The fast set covers changes to tutor behavior or memory. The full set precedes a model switch. Both make paid calls. See [backend guidance](../../backend/AGENTS.md).
- **MCP server:** hosted on Convex, signed in with a Flawlezz account (OAuth), tools for admin accounts only, every call logged with who made it. It runs invites, trials, budgets and usage and reads lesson logs; it never sees stored keys and cannot delete accounts.

## Engineering roadmap

The phases describe the original build sequence. Use the guides above for current behavior and scope.

| Phase | What                                                                                                              |
| ----- | ----------------------------------------------------------------------------------------------------------------- |
| 0     | Spikes (below) and the design round in Widgetbook                                                                 |
| 1     | Convex schema, sign in, invites and budgets through the MCP server, logs, the agent with its tools, evals, memory |
| 2     | Chat and lessons, inline questions, live activity, sources, settings, onboarding                                  |
| 3     | The visual system with its library and curators, the map                                                          |
| 4     | Voice, live voice, material triage, storage cleanup                                                               |
| 5     | Ship to invited people; retire the old app                                                                        |

The owner checks in after each phase and sees spike results and designs before anything is built on them.

## Phase 0 spikes

The original experiments asked the following questions. Their branches have been retired.

| Spike           | Question                                                                                     |
| --------------- | -------------------------------------------------------------------------------------------- |
| `convex-client` | Does dartvex stream an Agent component reply into Flutter, with sign in through Better Auth? |
| `dart-visuals`  | Can agent-written Dart run at runtime (flutter_eval) fast and safely on current Flutter?     |
| `parakeet`      | Does Parakeet run live on every platform, fast enough for live sums?                         |
| `live-voice`    | Gemini Live or OpenAI realtime for a short spoken language lesson?                           |

## Phase 0 results

These are historical measurements and prototype choices. Provider choices, screen layouts and pause detection in these tests do not prescribe the final experience.

Measured on the Linux desktop and on macOS plus the iOS simulator; Android, Windows and real phones are still to come. The spike branches are deleted; their lessons are recorded here.

### Convex client: yes, dartvex and Better Auth

- An Agent component reply streams live into Flutter, and a tool call shows as its own activity line. Sign up, sign in, sign out and restoring a session work through Better Auth (dartvex_auth_better).
- dartvex adds no delay: first token on screen at a median of 1.9 s, against 2.2 s with Convex's own JS client, of which about 0.75 s was the scripted model's pauses.
- The server sends text in batches every 200 to 250 ms; a small typewriter effect in the app evens it out.
- After a network cut it reconnects within about 1 s with nothing lost or doubled. A backend restart loses a reply unless the reply runs as a durable job (recovered in 3 of 4 runs, about 1 s slower to start). Phase 1 uses durable replies and finds out why one run failed.
- dartvex has no helper for Agent streams (the spike wrote one, 256 lines) and its code generator drops the stream data. convex_flutter has the same gaps.

### Visuals: yes, dart_eval with scene data

- dart_eval 1.0 runs tutor written Dart on Flutter 3.50: about 30 ms to compile from source on the device, 0.03 ms to load precompiled bytecode.
- The tutor's code returns scene data (graph, bars, plot, readouts, rules) that our own Flutter code draws and animates. That keeps it safe (a runaway loop stops after 400 ms in a background isolate), fast (about 60 fps, under 2 ms per step) and drivable by the host while it runs.
- A model's visuals ran at the first attempt in 14 of 15 tries; the 15th was fixed in one repair round.
- dart_eval does not catch wrong argument types in calls to our framework at compile time; a self check run every step catches them and sends the error back to the tutor.
- The first data-only prototype used dart_eval and on-device compilation. The flutter_eval alternative took 768 KB per program instead of 40 KB and lacked widgets.
- The second experiment let the tutor compose Flutter widgets directly with flutter_eval and fall back to drawing on a canvas. The current script runner uses the data approach described above.
- Real widgets (round 2): our parts (NodeGraph, BarChart, Plot, Readout) are widgets the tutor places in its own layout; `Sketch`, a free drawing canvas, is the fallback. Source to first painted frame 82 to 120 ms, playback 56 to 60 fps, live input changes 57 to 59 fps (one drag run dropped frames; needs a phone run).
- The 768 KB per program was 701 KB of flutter_eval function lists; keeping the compiled program in memory avoids shipping it and loads in 4 to 8 ms.
- The source is rewritten so loops and calls count against the 400 ms limit; runaway code, even inside a build, stops in under a second and the app keeps running.
- A model wrote 5 widget visuals: 4 passed the self check at the first try but only 2 looked right (a clipped panel, a hidden label). The fifth used valid Dart the interpreter cannot type (`List.generate`). Next: a layout check that catches clipping and hidden labels, bridges for the cheap missing widgets, and a phone benchmark.

### Visual harness and library

- Kit in `packages/visual_kit`, tutor scripting and eval in `packages/visual_script`, catalogue in `widgetbook/`.
- In the [generation run](../../packages/visual_script/eval/runs/lib-5/report.md), Claude Haiku 5.5 on low reasoning through OpenRouter passed 27 of 31 requests on the first try and 29 after one repair. Median time to first frame for passing requests was 10.3 s on familiar tasks and 12.0 s on held-out tasks, including lookup and checks. The worst was 20.1 s.
- The [edit run](../../packages/visual_script/eval/runs/lib-5-edit/report.md) asked the model to adapt a library example and return a complete file. Six of eight requests passed, compared with eight of eight for the same tasks in the generation run. Six took longer to finish. Neither run measured a small change to a live scene or a handoff between models.
- The kit fixes layout itself (labels move out on leader lines, things are pushed apart or shrunk, links bend around obstacles) instead of failing the visual. That removed every case over 30 s.
- Search: EmbeddingGemma 300M (local, 197 MB, about 23 ms) finds the right library entry or "nothing fits" 88% of the time; word matching 73%, Gemini embedding 83%. The harness looks up before the model writes.
- Look (vision judge, eval only): 43 seen, 39 held out, against 61 for the gallery concepts. Library entries score about 60 on their own. The model uses an entry when it is the literal subject (heart, eye, water molecule, up to 75) and draws plain diagrams when the entry is only a stand in.
- This round stopped after meeting its time budget. Visual quality still depended on finding illustrations of the actual subject.

### Lesson screen: the blend of Tape and Notebook

- Round one made three chat screens (a book page, a pinned stage, a full screen spotlight); all were rejected: a chat with a picture in it is not the product.
- Round two made three lesson concepts in Widgetbook ("Lesson concepts"): Tape (full stage, voice strip, threads), Notebook (stage plus a page of findings) and Trail (only the world). Trail fits only topics that are a place.
- Tested on a real abstract lesson from the old app (hard state vs soft state, 17 turns): Tape won the live moment but lost the record; Notebook kept a readable record and started well but lost immersion on a phone. The blend keeps both and holds up after 17 turns.
- Still weak: a sideways phone is too low for stage, tutor line and strip; threads are faded over the scene, not routed around it.
- Needed from the kit: hold a part until the tutor releases it, stills of a scene state, restoring any earlier state, and sizing a scene by width as well as height (labels collide on a tall phone stage).

### Speech to text: yes on desktop, Fluid Speech Pro; phones unproven

- Last word shown a median of 0.29 s after it was spoken (worst 0.52 s), with 4 threads and cutting the turn at pauses, using about 3 cores while another job loaded the machine.
- Fixed 15 s windows alone give 0.47 s and can double a number cut at a window edge ("2.5.5"), so turns are cut at pauses with a proper pause detector (Silero VAD).
- The model is 670 MB on disk, about 1.2 GB in memory (1.4 GB at peak), and loads in 3.9 s cold. English and Dutch were exact on synthetic speech; there is no microphone on the test machine.
- FluidAudio (Core ML) through a small Swift plugin on iOS and macOS; sherpa_onnx (ONNX on the CPU) on Android, Windows and Linux.
- Biggest risk: memory and speed on mid range Android phones. Test a real phone with real Dutch recordings first.
- Fluid Speech Pro's ONNX build runs through sherpa_onnx unchanged, live with pause cutting. On a quiet Linux desktop with 4 threads: full precision 0.12 s median (2.7 GB memory, 2.67 GB download); its int8 build 0.86 s (0.9 GB, 801 MB), 0.75 s on 8 threads; base Parakeet 0.23 s for comparison. Synthetic clips can't show Fluid's accuracy edge; real recordings with the old app already did.
- The prototype plan used Core ML through FluidAudio on Apple, full precision on Windows and Linux desktops (decided: no int8 on desktop); int8 only where a phone needs it; Android is high risk until a real phone proves it. Licence CC BY 4.0, credit required.

### Live voice experiment with Gemini Live and a pronunciation judge

- Only Gemini was tried, by the owner's choice. `gemini-4-live` is fast and smooth enough for a spoken Korean lesson, but inside a lesson it hears the word it expects, not the pronunciation.
- 0.75 s median from the learner stopping to the tutor's first audio when the app sends its own end of speech signal (1.5 s with the server's detection alone). Barge in stops the tutor within 110 to 145 ms.
- About $0.02 to $0.08 a minute; each turn re-counts the whole context, so longer sessions cost more per minute.
- Pronunciation: caught 1 of 7 errors inside the lesson. A separate strict judge call caught 5 of 6 but took 1.5 to 4.8 s and flagged half the correct clips, so the judge needs work.
- What broke: extra tutor turns after non blocking tool calls, repetition, made up and skipped tool calls, stage directions read aloud.
- The experiment proposed ephemeral tokens, blocking tools and a separate pronunciation check. Its pause detector measured conversational latency. In [explicit handover](../teaching.md#thinking-aloud), silence never submits a turn.
- Tested with synthetic speech only (no microphone on the test machine).

### Apple runs: all four work on macOS; iPhone unproven

- Convex client: first token 1.28 s on screen on macOS, 1.26 to 1.29 s in the iOS simulator.
- Visuals: first frame 38 to 75 ms, 110 to 120 fps on macOS.
- Speech to text: Fluid Speech Pro through FluidAudio on the Neural Engine, last word 0.14 s, about 0.2 GB, a fifth of a core (sherpa_onnx: 0.29 s, 1.2 GB, 2.6 cores). Every test sentence right through the real microphone apart from number and spelling forms.
- Live voice: works only with echo cancelling (0.67 s to the reply, no self interruptions; without it the tutor cut itself off 46 times in 3 minutes). Needs one native audio plugin that both records and plays.
- To solve: Core ML recompiles Fluid Speech Pro on every load (20 to 28 s); App Nap slowed listening about 20x when the window was in the background, so the app must keep itself awake while listening; dictation picked up people talking nearby.
- The simulator runs debug builds on the CPU, so its numbers are not iPhone numbers.
