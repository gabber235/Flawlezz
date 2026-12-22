# Voice contract

> This describes the first Flawlezz app, last released as [v0.3.1](https://github.com/gabber235/Flawlezz/tree/v0.3.1). Its code is no longer on `main`. See [the rewrite](rewrite/README.md) for the current app.

How the shell, the screen and the engine share voice. Decided with the owner: voice works on macOS, Windows and Linux; the learner picks the recognizer, like web search; Apple speech on the Mac needs no download; other ways run everywhere.

## Flow

1. The screen asks the shell to listen with the chosen recognizer.
2. The shell captures the microphone (cpal), runs the recognizer, and emits the whole text heard so far in this turn each time it changes.
3. The screen forwards it to the engine: `{ type: "hear", conversationId, words }` (protocol/src/commands.ts).
4. The engine keeps `conversation.listening = { words, sums }` and publishes `{ type: "listening", listening }` events (protocol/src/conversation.ts). It works out sums eagerly: the background model (the learner's pick in settings, else a fast model on the tutor's provider, else the tutor's model) turns the words into expressions, mathjs computes them, one model call in flight, the newest words next. A result the learner wants in another unit ("in megabits per second") is a mathjs conversion (`s2 to Mb/s`), shown as "in Mb/s".
   4a. A question card's draft lives in the conversation (`answerDrafts`, by ask name): the answer's text, or that the learner said they don't know (`{ dontKnow: true }`). Typing in the card saves it with `draft-answer`, which replaces a kept I don't know. While the learner talks with a card open (the newest complete unanswered ask block, followed as new cards arrive), the engine shows a live draft in `listening.answer` (protocol/src/conversation.ts `HeardAnswer`): the background model writes it and the words it came from, starting from the saved draft, and it can use a sum's result. When the learner gives up on the question ("I don't know") the live answer says so (`dontKnow`) and the card marks its I don't know button; thinking aloud, a hedge, or not knowing something else while still answering is not that. The engine itself hears "lock it in" (a complete phrase that ends what was said, not negated or asked): it waits, a few seconds at most, for the sums of the words and then the draft to catch up, so a draft that points at a sum ("so you fill that in") has it; then it locks what the card holds (a heard I don't know, the live draft, or else the saved draft, a kept I don't know too), ends the turn, and the screen stops the microphone when `listening` goes away.
5. The learner taps stop: the screen tells the shell to stop and sends `{ type: "stop-hearing", conversationId, send: true }`. An answer heard on the open card this turn becomes the card's saved draft, and so does a heard I don't know: the card keeps its I don't know button marked, and Lock in or that button locks it. When something else could take the words (a question card is open) or the tutor is still replying, the words wait in `conversation.queued` (with their sums, added to any words already waiting): locking the card takes them along to the tutor as the answer's `said`, `send-queued` sends them as a message, `drop-queued` drops them, and talking again adds to them. Otherwise the engine adds the learner message at once (a text part with the raw words, then a `sums` part when there are sums), clears `listening`, and the tutor replies; the bubble later shows the words tidied by the background model (a `text-tidied` event sets `tidied` on its text part) while the tutor keeps the words as heard. `send: false` drops this turn's words and leaves the card's draft and the queue as they were.

On the phone the same screen code runs, with the phone's recognizer, and sends the same commands to the Mac.

## Shell API (Tauri commands and events)

All names are snake_case on the Rust side; the screen calls them through `@tauri-apps/api`.

```ts
type RecognizerId = "apple" | "fluid";

interface Recognizer {
  id: RecognizerId;
  name: string;            // "Apple speech", "Fluid Speech Pro"
  note: string;            // one line on trade offs, for the learner
  available: boolean;      // runs on this platform at all (Apple: macOS only)
  ready: boolean;          // can listen now (Fluid: model downloaded)
  downloadMb?: number;     // size to download before it is ready
  chosen: boolean;         // the learner's pick; exactly one available recognizer is chosen
  languages: string;       // "English and Dutch", for the learner
}

invoke("voice_recognizers"): Promise<Recognizer[]>
invoke("voice_choose", { id }): Promise<void>               // remembered in the app data folder
invoke("voice_download", { id }): Promise<void>             // resolves when done; progress as events
invoke("voice_start"): Promise<void>                        // listens with the chosen recognizer; asks for the microphone the first time
invoke("voice_stop"): Promise<void>

event "voice-heard":    { text: string }                    // the whole turn so far, each time it changes
event "voice-level":    { level: number }                   // 0 to 1, about 15 per second, for a live microphone glyph
event "voice-download": { id, doneMb: number, totalMb: number }
event "voice-stopped":  { problem?: string }                // listening ended; problem in words for the learner when it failed
```

Defaults: on macOS the chosen recognizer starts as `apple`. Fluid Speech Pro (a Parakeet v3 fine tune, multilingual including Dutch) runs as Core ML on the Neural Engine through FluidAudio, so it keeps up while builds fill the CPU; it is Mac only. It downloads into the app data folder on request (about 650 MB) and a choice saved as `parakeet` reads as `fluid`. Its first load on a Mac takes about 50 s while the Neural Engine compiles it, so the shell loads it in the background at start when it is the choice, and keeps it loaded between turns. Live text comes from FluidAudio's incremental session, which keeps finished 15 s windows and recognizes only the unfinished tail again, at most every 400 ms. More recognizers (Windows' built in speech, cloud speech to text) fit behind the same list later.

The engine journals every conversation command, conversation event, model call (what it was asked, its reply or error, how long it took), the decisions it makes by itself such as a lock that found nothing, and every problem, in the app data folder under `journal`: one JSON line per entry, one file per day (UTC), earlier days gzipped, kept two weeks (engine/src/journal.ts). The shell writes its own file beside it (`shell-2026-12-04.jsonl`, shell/src/journal.rs): voice turns starting and stopping (with the problem when one failed), each turn's audio file, recognizer downloads, the engine's stderr and exit, and its own problems; the engine gzips and deletes the shell's days too. Read a day with `zcat 2026-12-04.jsonl.gz | jq`. Commands outside conversations are left out, since they can carry keys.

The shell keeps the audio of the last 5 turns (at the microphone's rate, before resampling) in the app data folder under `voice/turns`, so a recognizer problem can be replayed with `cargo run --example hear -- fluid <file.wav>`.

Outside Tauri (the screen in a plain browser during development) voice is not available; the screen offers a scripted stand in so the flow can be seen and recorded.
