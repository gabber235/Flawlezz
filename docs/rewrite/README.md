# Flawlezz 2

The rewrite: a Flutter app on every device, talking to one hosted backend on Convex. The app on `main` is frozen as of 12 December 2026; it is still used day to day, but nothing changes in it. This branch replaces it, and the old folders go at launch.

Every decision below was made by the owner in the planning rounds of 12 December 2026.

## The core rule

**A few small primitives; the tutor composes everything else.** No bolted-on modes. A flashcard deck, a daily review or a study plan is something the tutor builds from primitives and offers ("would you like me to...?"), then adapts to the person. It must be generally capable from the start: any subject, any kind of learning, understanding and memorization alike.

## Product

- **Lessons stay as they are.** Their length and the natural breaks between them are right.
- **The tutor acts across time.** It schedules things for itself and reaches out with notifications, on a rhythm the learner agreed or by its own judgement when the learner allows it.
- **The tutor adapts freely,** without asking first, and everything can be undone. It follows what the learner likes and dislikes.
- **Material:** the tutor triages whatever comes in: it peeks first, then just looks or reads it fully into the map, and asks only when unclear. Sources: files and photos, the phone camera, the share sheet, whole folders. Reading logged-in websites comes later.
- **Memory:** keyed notes the tutor creates, updates, merges and retires (facts, plans, preferences, teaching rules), plus a separate knowledge model with the strength and decay of each idea, which feeds the map and reviews. The learner sees and fixes memory by asking in chat or in a settings list. Built in phase 1.
- **Map:** one per subject, designed by the tutor from map components and guidelines, saved, and grown over time. It shows progress, the plan ahead, connections and what is fading. A view across subjects is a one-time visual on request. At the end of a lesson the learner reads the tutor's last words before the map takes over.
- **Visuals:** no JavaScript. The tutor writes Dart against our own framework and widget library, run at runtime. Visuals may build in the background while the learner reads; past about 30 seconds they are no longer useful. The tutor can drive a visual's inputs live.
- **Questions in the chat** are small visuals with polished answer pieces (order, match, tap, number, speak). Multiple choice is the tutor's call, guided by the teaching guidelines.
- **Curators, not the tutor,** keep the shared component library small and good: background processes group similar visuals and extend existing components instead of adding near duplicates. Hosted users' visuals feed it by default; own-key users opt in (curation runs on their key) or out (their visuals are not read; they still get the shared library).
- **Voice:** local first, Parakeet (the model behind Fluid) on every platform, no recognizer choice. Device speech as fallback, cloud speech as backup. Dictation is the default; the tutor switches a lesson into live two-way voice when it fits, with one tap back to text. It speaks aloud only when sound matters. Live sums can be turned off from the chat.
- **Look:** bright, tactile and playful, more polished than before: a calm base with playful moments. Juice is saved for wins, skips and lesson ends, at a level chosen at onboarding.
- **First run:** one screen connects a model (a hosted invite or an own key); the tutor asks the rest in chat; the voice model downloads in the background.
- **Dropped:** the code workspace and its VM, phone pairing, the Tauri shell. The writing pad is parked.

## Platform and backend

- **Flutter** for iOS, Android, macOS, Windows and Linux. Web only if it costs little. **Widgetbook** catalogues every widget, and a design round there comes before any screen.
- **Convex** with its Agent component and other components. **dartvex** is the Flutter client; convex_flutter is the fallback.
- **Keys:** anyone brings their own key; hosted keys are invite only, as a free trial with a budget. No payments yet, no subscription logins.
- **Operations through a project MCP server** (invites, trials, budgets, usage, logs), not an admin view.
- **Logs:** everything, in detail, for evals, later fine-tuning and finding bad moments. Said plainly at sign-up; anyone can opt out; raw audio only by opt-in.
- **Storage:** extracted text is kept; original files are deleted 30 days after last use; a soft cap per person.
- **Self-hosting** is possible in theory, never a priority.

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
