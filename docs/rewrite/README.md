# Flawlezz 2

[Current milestone and blockers](status.md)

The rewrite: a Flutter app on every device, talking to one hosted backend on Convex. It replaced the first app on `main` on 22 December 2026. The first app was frozen on 12 December and stays available as [v0.3.1](https://github.com/gabber235/Flawlezz/tree/v0.3.1).

The original planning rounds took place on 12 December 2026. The tutor home decision was added on 21 December.

## The core rule

**A few small primitives; the tutor composes everything else.** No bolted-on modes. A flashcard deck, a daily review or a study plan is something the tutor builds from primitives and offers ("would you like me to...?"), then adapts to the person. It must be generally capable from the start: any subject, any kind of learning, understanding and memorization alike.

## Product

- **Tutor home:** A new visit opens a fresh conversation with the tutor. Earlier conversations remain available in history. The tutor draws on the learner's goals, memory and recent work to suggest one concrete next step, explain why it fits and offer up to two alternatives. A new learner can just say what they want to learn.
- **Returning to the app:** An active lesson always reopens where the learner left it, even after hours away. When the learner leaves from home, keep that conversation for a quick switch and open a fresh one after an hour away. Count time in the background only. Reading or typing in the foreground never resets a conversation.
- **Before a lesson:** The learner can ask a quick question, change the plan, correct a memory or adjust how the tutor teaches. Bring decisions that need the learner's approval into this conversation. Keep routine review of old conversations and memory maintenance out of the way. Home exchanges stay separate from lessons and never count as graded answers.
- **Start:** The learner can negotiate a suggestion before committing. For example, “I only have five minutes” changes the proposal. Pressing Start takes the agreed plan into a separate lesson with an animated transition. A reconnect must preserve the conversation and avoid repeating the greeting or creating a second lesson.
- **Lessons stay as they are.** Their length and the natural breaks between them are right.
- **The tutor acts across time.** It schedules things for itself and reaches out with notifications, on a rhythm the learner agreed or by its own judgement when the learner allows it.
- **The tutor adapts freely,** without asking first, and everything can be undone. It follows what the learner likes and dislikes.
- **Material:** the tutor triages whatever comes in: it peeks first, then just looks or reads it fully into the map, and asks only when unclear. Sources: files and photos, the phone camera, the share sheet, whole folders. Reading logged-in websites comes later.
- **Memory:** keyed notes the tutor creates, updates, merges and retires (facts, plans, preferences, teaching rules), plus a separate knowledge model with the strength and decay of each idea, which feeds the map and reviews. The learner sees and fixes memory by asking in chat or in a settings list. Built in phase 1.
- **Map:** one per subject, designed by the tutor from map components and guidelines, saved, and grown over time. It shows progress, the plan ahead, connections and what is fading. A view across subjects is a one-time visual on request. At the end of a lesson the learner reads the tutor's last words before the map takes over.
- **Visuals:** no JavaScript. The tutor writes Dart against our own framework and widget library, run at runtime. Visuals may build in the background while the learner reads; past about 30 seconds they are no longer useful. The tutor can drive a visual's inputs live.
- **Visual harness:** the kit exists so the tutor can make a really good visual for any topic within 30 seconds, from request to first frame, including checks and one repair. It is judged by an eval over many varied topics, never by polishing single scenes. Quality lives in the kit (high level parts, automatic label placement, good defaults) so the tutor writes little code.
- **Visual library:** slow library, fast compose. Rich illustrated subjects and scene layouts are built offline by a strong model; in a lesson the fast model searches the shared library (`search_library` tool), picks a layout and fills it in. A background curator regularly reviews recent chats, extracts components worth sharing (batch model calls where possible), and merges, expands and prunes the library. Hosted users run on the hosted key, everyone else on their own key; anyone can opt out and still use the shared library. Built properly in phase 3; phase 0 proves it in the harness.
- **Visual language:** big visuals are illustrated scenes with depth, light and motion (see `docs/rewrite/design/`); small visuals (finding stills, questions) are clean objects in the same style. The stage follows the app: a night stage with glowing objects in dark mode, daylight (soft sky to warm ground, real shadows, bold colour) in light mode. Backgrounds vary by topic: a set of settings (sky and land, space, underwater, inside a cell, lab bench, city, map table, studio) the tutor picks with one word, each in a day and a night version. Scenes are quietly alive between steps, with big motion only when a step plays. You grab the objects themselves; sliders only where no object fits. Steps use one standard bar (previous, pause, next) that waits at the end of each part; phones turn sideways.
- **Lesson screen: not a chat.** Voice first, typing as backup. The stage fills the screen with one tutor line and the learner's live words on a voice strip; threads run from the words the tutor picked up to what it changed. When something is settled the tutor drops a finding into a notebook (a still, the real number, what the learner said); an open question stays as a "Still open" item. The notebook pulls open (side pane on desktop, sheet on phone) to look back, and choosing a finding puts that moment back on the stage. A lesson opens with the notebook open (last findings, today's question, key terms) while the first scene is drawn. No fixed lesson outline: the tutor adapts freely. The tutor can hold a scene for a prediction, then play on. Look: an apricot page by day and an aubergine one at night around the stage; each region of a subject has its own colour, carried by its land on the map, its findings and its notes; panels and buttons stand on a solid edge like keys; one green always means voice; Bricolage Grotesque for the tutor's line, Atkinson Hyperlegible Next for reading, Shantell Sans for the learner's own words.
- **Questions** are small visuals with polished answer pieces (order, match, tap, number, speak). Multiple choice is the tutor's call, guided by the teaching guidelines.
- **Curators, not the tutor,** keep the shared component library small and good: background processes group similar visuals and extend existing components instead of adding near duplicates. Hosted users' visuals feed it by default; own-key users opt in (curation runs on their key) or out (their visuals are not read; they still get the shared library).
- **Voice:** local first, Fluid Speech Pro (FluidVoice Labs' fine tune of Parakeet, far more accurate than base Parakeet) on every platform: its Core ML build through FluidAudio on Apple, its ONNX build elsewhere. No recognizer choice. Device speech as fallback, cloud speech as backup. Dictation is the default; the tutor switches a lesson into live two-way voice when it fits, with one tap back to text. It speaks aloud only when sound matters. Live sums can be turned off from the chat.
- **Tutor tone:** the learner is a capable adult. The tutor speaks like a knowledgeable peer: plain, direct, calm, normal adult voice and pace. No praise words, cheerleading, sing-song, diminutives or talking down; a right answer gets a short neutral confirmation, a wrong one a precise note. This holds for text and every spoken voice, and the developer picks the voice by ear (live voice: Finn). The voice is multilingual: no fixed language or locale voice; it speaks whatever the lesson needs.
- **Look:** bright, tactile and playful, more polished than before: a calm base with playful moments. Juice is saved for wins, skips and lesson ends, at a level chosen at onboarding.
- **First run:** one screen connects a model (a hosted invite or an own key); the tutor asks the rest by voice and finds the starting point by probing with real questions about the subject, never by asking the learner to rate what they know; the voice model downloads in the background.
- **Dropped:** the code workspace and its VM, phone pairing, the Tauri shell. The writing pad is parked.

## Platform and backend

- **Flutter** for iOS, Android, macOS, Windows and Linux. Web only if it costs little. **Widgetbook** catalogues every widget, and a design round there comes before any screen.
- **Convex** with its Agent component and other components. **dartvex** is the Flutter client; convex_flutter is the fallback.
- **Keys:** anyone brings their own key; hosted keys are invite only, as a free trial with a budget. No payments yet, no subscription logins.
- **Operations through a project MCP server** (invites, trials, budgets, usage, logs), not an admin view.
- **Logs:** everything, in detail, for evals, later fine-tuning and finding bad moments. Said plainly at sign-up; anyone can opt out; raw audio only by opt-in.
- **Storage:** extracted text is kept; original files are deleted 30 days after last use; a soft cap per person.
- **Self-hosting** is possible in theory, never a priority.

## Phase 1 decisions

- **Backend:** Convex Cloud.
- **Own keys** are stored encrypted on the server and never sent back to any app; the backend makes every model call.
- **Sign in:** Better Auth with Apple, Google and a 6 digit email code. Sign in comes first, then connecting a model; no guest accounts.
- **Providers:** Anthropic, OpenAI, Google and OpenRouter. The hosted trial model is chosen by the evals, starting with Claude Sonnet 5.5.
- **Logs:** recent weeks live in Convex; a nightly job archives older ones to Cloudflare R2. Kept until the account is deleted.
- **Notes recall:** before each learner message a word search and an exact meaning search (multilingual embedding, bge-m3 or similar) find candidate notes, fused by rank; a cheap judge keeps at most 3, placed after the message and not repeated while still in context. A short profile (goal, exam date) stays in the prompt, and the tutor can call a `recall` tool. Based on earlier research: notes placed after the message beat notes in the prompt (18 of 19 against 15 of 19), approximate vector search missed most true matches, and changing the start of the prompt breaks the cache.
- **Knowledge strength:** FSRS, fed by the tutor's own grade of each answer (again, hard, good, easy).
- **Evals:** simulated learners seeded from real logged lessons play full lessons across many subjects; a model judges tone, probing, content, tool calls and notes. A small fast set runs as a local check on every change to prompts, tools or memory; the full set runs before any model switch.
- **MCP server:** hosted on Convex, signed in with a Flawlezz account (OAuth), tools for admin accounts only, every call logged with who made it. It runs invites, trials, budgets and usage and reads lesson logs; it never sees stored keys and cannot delete accounts.

## Phases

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

Each spike lives in `spikes/rewrite-*`, answers one question, and records its answer in its README. Spikes are thrown away once their lessons are here.

| Spike           | Question                                                                                     |
| --------------- | -------------------------------------------------------------------------------------------- |
| `convex-client` | Does dartvex stream an Agent component reply into Flutter, with sign in through Better Auth? |
| `dart-visuals`  | Can agent-written Dart run at runtime (flutter_eval) fast and safely on current Flutter?     |
| `parakeet`      | Does Parakeet run live on every platform, fast enough for live sums?                         |
| `live-voice`    | Gemini Live or OpenAI realtime for a short spoken language lesson?                           |

## Phase 0 results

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
- Use dart_eval alone, not flutter_eval (768 KB per program instead of 40 KB, and missing widgets). Compile on the device; no compile service.
- Decided by the owner: real Flutter widgets written by the tutor (flutter_eval) are the default, with free drawing (a canvas layer drawn and animated by our code) as the fallback; framework scene widgets are building blocks inside them. A follow up spike must bring the program size down, fill the missing widgets, and keep inputs drivable from outside.
- Real widgets (round 2): our parts (NodeGraph, BarChart, Plot, Readout) are widgets the tutor places in its own layout; `Sketch`, a free drawing canvas, is the fallback. Source to first painted frame 82 to 120 ms, playback 56 to 60 fps, live input changes 57 to 59 fps (one drag run dropped frames; needs a phone run).
- The 768 KB per program was 701 KB of flutter_eval function lists; keeping the compiled program in memory avoids shipping it and loads in 4 to 8 ms.
- The source is rewritten so loops and calls count against the 400 ms limit; runaway code, even inside a build, stops in under a second and the app keeps running.
- A model wrote 5 widget visuals: 4 passed the self check at the first try but only 2 looked right (a clipped panel, a hidden label). The fifth used valid Dart the interpreter cannot type (`List.generate`). Next: a layout check that catches clipping and hidden labels, bridges for the cheap missing widgets, and a phone benchmark.

### Visual harness: fast and reliable; look waits on the library

- Kit in `packages/visual_kit`, tutor scripting and eval in `packages/visual_script`, catalogue in `widgetbook/`.
- 31 requests (20 seen, 11 held out), Claude Haiku 5.5 on low reasoning through OpenRouter: 27 of 31 pass first try, 29 after one repair; median 11 to 12 s, worst 20 s to first frame, lookup and all checks included. About 50 lines of code per visual.
- The kit fixes layout itself (labels move out on leader lines, things are pushed apart or shrunk, links bend around obstacles) instead of failing the visual. That removed every case over 30 s.
- Search: EmbeddingGemma 300M (local, 197 MB, about 23 ms) finds the right library entry or "nothing fits" 88% of the time; word matching 73%, Gemini embedding 83%. The harness looks up before the model writes.
- Look (vision judge, eval only): 43 seen, 39 held out, against 61 for the gallery concepts. Library entries score about 60 on their own. The model uses an entry when it is the literal subject (heart, eye, water molecule, up to 75) and draws plain diagrams when the entry is only a stand in.
- Decided: stop here. Speed is solved; the library grows with literal subjects through the curator in phase 3.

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
- Plan: Core ML through FluidAudio on Apple; full precision on Windows and Linux desktops (decided: no int8 on desktop); int8 only where a phone needs it; Android is high risk until a real phone proves it. Licence CC BY 4.0, credit required.

### Live voice: partly, Gemini Live with a separate pronunciation judge

- Only Gemini was tried, by the owner's choice. `gemini-4-live` is fast and smooth enough for a spoken Korean lesson, but inside a lesson it hears the word it expects, not the pronunciation.
- 0.75 s median from the learner stopping to the tutor's first audio when the app sends its own end of speech signal (1.5 s with the server's detection alone). Barge in stops the tutor within 110 to 145 ms.
- About $0.02 to $0.08 a minute; each turn re-counts the whole context, so longer sessions cost more per minute.
- Pronunciation: caught 1 of 7 errors inside the lesson. A separate strict judge call caught 5 of 6 but took 1.5 to 4.8 s and flagged half the correct clips, so the judge needs work.
- What broke: extra tutor turns after non blocking tool calls, repetition, made up and skipped tool calls, stage directions read aloud.
- Plan: the app connects straight to Google with an ephemeral token from Convex and sends end of speech from its own pause detector; tools are blocking and run as Convex mutations; transcripts go into the thread at each turn; pronunciation goes to a judge behind a `check_pronunciation` tool. Next: a real microphone with echo and real learner recordings.
- Tested with synthetic speech only (no microphone on the test machine).

### Apple runs: all four work on macOS; iPhone unproven

- Convex client: first token 1.28 s on screen on macOS, 1.26 to 1.29 s in the iOS simulator.
- Visuals: first frame 38 to 75 ms, 110 to 120 fps on macOS.
- Speech to text: Fluid Speech Pro through FluidAudio on the Neural Engine, last word 0.14 s, about 0.2 GB, a fifth of a core (sherpa_onnx: 0.29 s, 1.2 GB, 2.6 cores). Every test sentence right through the real microphone apart from number and spelling forms.
- Live voice: works only with echo cancelling (0.67 s to the reply, no self interruptions; without it the tutor cut itself off 46 times in 3 minutes). Needs one native audio plugin that both records and plays.
- To solve: Core ML recompiles Fluid Speech Pro on every load (20 to 28 s); App Nap slowed listening about 20x when the window was in the background, so the app must keep itself awake while listening; dictation picked up people talking nearby.
- The simulator runs debug builds on the CPU, so its numbers are not iPhone numbers.
