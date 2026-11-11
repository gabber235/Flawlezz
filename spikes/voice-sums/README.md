# voice-sums (throwaway spike)

Can "voice sums" work on real speech: live transcript, eager sums above the words that edit themselves
on self corrections, fast enough, correct enough, cheap enough for very long sessions?
Approach: speech to text, then a model writes mathjs expressions, then mathjs computes (the model never does arithmetic).

Machine: M1 Max, 64 GB, macOS 27.0.1. Other projects' builds kept the load average between 30 and 230 during
most runs (logged per run in `results/stt-load.log` and in each result's `load` field). Local models ran
at load 4 to 11. Audio: 29 cases (26 English, 3 Dutch) rendered with macOS `say`
(Samantha and Daniel for English, Xander for Dutch): 55 clips, 215 s. No real voice clips were recorded yet
(see `RECORD.md`, `record.ts`).

## Results

### 1. Speech to text (real time pace, 0.1 to 0.5 s chunks; `results/stt-summary.json`)

| engine | tail p50 / p90 (s) | update gap (s) | sums right, end to end* |
|---|---|---|---|
| Apple SpeechTranscriber (en) | 0.25 / 0.62 | 0.95 | 50/52 |
| Apple DictationTranscriber (en, nl) | 0.11 / 0.33 | 0.30 | 46 to 49/52, 1 wrong sum left |
| Parakeet v3, windowed re-decode | 0.0 / 0.64 | 0.51 | 50 to 51/52 |
| Parakeet v2, native streaming API | 0.51 / 10.9 | 0.26 | 38 to 40/52 |
| Whisper small, windowed | 0.33 / 2.28 | 0.51 | 51/52 |
| Whisper large v3 turbo, windowed | 3.98 / 13.6 | 0.80 | 50/52 (but falls behind) |

tail = from the end of the last spoken word to the full words on screen. *Final transcript, then Gemini 3.1 Flash Lite or
DeepSeek V4.1 Flash, then mathjs.

- Apple engines keep real time even at load 200 (they do not use the GPU). SpeechTranscriber has no Dutch; DictationTranscriber does.
- DictationTranscriber writes maths as symbols ("1200-875", "2/3+1/4", "360 ÷ 12") but merged "thirty two, thirty two what" into "3232 W".
- Parakeet's streaming API (context 256) costs 255 ms per 0.25 s chunk: just real time, so it falls behind under load and
  mishears ("fifteen percent of eighteen"). Offline decoding of the growing buffer every 0.5 s costs about 0.3 s and stays accurate.
- Whisper turbo needs 825 ms per decode of 6 s, too slow to re-decode every 0.5 s on this machine under load.

### 2. Extraction on the spoken text (`results/extract-ref-*.json`, 3 repeats in `results/reps/`)

| model | right (strict units) | p50 / p90 ms | $/call |
|---|---|---|---|
| Gemini 3.1 Flash Lite | 29/29 x3 (29) | 820 / 980 | 0.000204 |
| DeepSeek V4.1 Flash | 29/29 x3 (28) | 790 / 1080 | 0.000030 to 0.000042 |
| Claude Haiku 5.5 | 29/29 x3, one run 27 (27) | 1150 / 1850 | 0.000118 |
| Qwen3 30B A3B online | 28/29 x3 (24) | 930 / 1440 | 0.000062 |
| qwen3:30b-a3b local (Ollama, idle machine) | 27/29 (23) | 1220 / 2970 | 0 |
| gpt-oss-20b | 27/29 (22) | 930 / 1790 | 0.000027 |
| Ministral 8B | 26/29 (21) | 1240 / 2000 | 0.000036 |
| Gemini 2.5 Flash Lite | 25/29 (25) | 930 / 1110 | 0.000070 |
| gpt-5-nano | 19/29 (18) | 2020 / 2740 | 0.000044 |
| qwen3:4b local (idle machine) | 18/29 (15) | 1190 / 1850 | 0 |

"right" accepts the right number with its unit left off; "strict" also needs the unit. A wrong unit always fails.

### 3. Eager and self editing on partial transcripts (`results/eager-*.json`)

Replays the recorded STT partials at their real timing; calls the model on each text change, one call in flight,
newest text next; each reply replaces the screen.

| STT + model | right at end | wrong sum left | right after speech p50 / p90 | clips with a transient value |
|---|---|---|---|---|
| Parakeet v3 windowed + DeepSeek | 51/52 | 0 | 0.88 / 1.63 s | 15 |
| Parakeet v3 windowed + Gemini 3.1 FL | 51/52 | 0 | 0.96 / 1.63 s | 20 |
| Apple SpeechTranscriber + DeepSeek | 51/52 | 0 | 1.34 / 2.21 s | 13 |
| Apple SpeechTranscriber + Gemini 3.1 FL | 51/52 | 0 | 1.19 / 1.93 s | 19 |
| Apple SpeechTranscriber + Haiku 5.5 | 51/52 | 1 | 1.96 / 3.09 s | 15 |
| Apple SpeechTranscriber + qwen3 30b local | 45/52 | 1 | 2.52 / 5.04 s | 32 |

- Transient values are mostly half spoken numbers ("1200 minus 8" shows 1192 until "hundred and seventy five") and
  correct for what was said so far; they self correct on the next call. A few clips end with an extra side sum
  ("32 W" from a misheard "32 what").
- Firing calls without waiting (`POLICY=overlap`) saved 0.05 to 0.3 s but doubled the calls. Not worth it.
- One DeepSeek run had 11 s calls for its whole duration (provider side). Plan a fallback route.

### 4. Cost per hour of talking (`results/cost.json`)

Measured eager rate: 1.34 calls per second of speech (4,825 calls per hour of nonstop talking), about 450 tokens in
and 35 to 60 out per call.

| part | $/hour, every partial | $/hour, gated (assumed 25% of talk) |
|---|---|---|
| DeepSeek V4.1 Flash | 0.20 | 0.05 |
| Qwen3 30B online | 0.30 | 0.08 |
| Haiku 5.5 | 0.57 | 0.14 |
| Gemini 3.1 Flash Lite | 0.99 | 0.25 |
| Online STT (published prices, not measured) | Soniox 0.12, AssemblyAI Universal Streaming 0.15, ElevenLabs Scribe v2 RT 0.39, Deepgram Nova-3 0.29 to 0.46, OpenAI realtime about 1.02 | |
| Local STT (Apple, Parakeet) | 0 | |

Gated means calling only when recent words contain a number or a correction; the 25% share is an assumption, not measured.
Online STT prices are from vendor and aggregator pages as of November 2026 (deepgram.com/pricing, assemblyai.com/pricing,
elevenlabs.io/pricing/api, soniox.com/pricing, OpenAI via aggregators).

## Calculator fixes found

mathjs needed three fixes, all in `sums.ts`: "min" is the minimum function, not minutes; "12 / 1 h" parses as
(12 / 1) h and "x / 100 Mb/s" as (x / 100 Mb) / s (fixed by grouping "number unit" quantities); plural money words.

## Run it

```sh
bun install; bun gen-audio.ts                       # clips into audio/
swiftc -O stt/main.swift -o stt/apple                # Apple harness
uv venv stt/.venv --python 3.12 && uv pip install --python stt/.venv/bin/python parakeet-mlx mlx-whisper soundfile numpy
./stt/run-all.sh; ./stt/run-parakeet-window.sh; bun analyze-stt.ts
OPENROUTER_API_KEY=... ./run-extract.sh ref          # or an STT engine name as source
OPENROUTER_API_KEY=... bun eager.ts openrouter:deepseek/deepseek-v4.1-flash parakeet-win-v3-en
bun cost.ts
bun record.ts                                        # record real voice clips (RECORD.md)
```
