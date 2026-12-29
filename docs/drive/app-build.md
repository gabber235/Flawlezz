# App build

Historical build record for the first app ([app design record](app-design/record.yaml), [original product brief](https://github.com/gabber235/Flawlezz/blob/v0.3.1/docs/product.md)). See [current product decisions](../product.md) for the Flutter app.

## Goal

Build the main application. The owner: "Make sure that everything feels very polished, and you do some reviews on your own code." Every slice started with failing tests, left the app working, and was checked in the running app.

## Decided

| Decision                             | In the owner's words, and why                                                                                                                                                                                                                                                    |
| ------------------------------------ | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Three parts                          | "Engine (TypeScript on Bun, sidecar in the Mac app, owns all state and the tutor loop with pi-ai), Shell (Rust, Tauri 2: starts the engine, Keychain, iroh for the phone), Screen (one React UI for Mac and phone that only shows the stream)."                                  |
| The engine owns the keychain         | "the engine keeps credentials in the Mac keychain through Bun.secrets, as pi-ai's credential store, instead of the shell." pi-ai refreshes tokens inside one store; a shell round trip for every save would split that.                                                          |
| Every provider from day one          | "Not only OpenRouter: every provider pi-ai supports is built in from day one", each with its own sign in.                                                                                                                                                                        |
| A default model and a picker         | "a good default tutor model per provider, a searchable picker right after connecting and in the chat header."                                                                                                                                                                    |
| The tutor manages the chat           | "The agent needs to be able to manage how the chat looks ... it must prioritize, deprioritize and highlight, to manage information overload." Built as attention levels plus named blocks the tutor can update in place, pin, fold or remove.                                    |
| Search the whole web                 | "all of them. we want all of them to be possible": Brave, Tavily, Exa, OpenRouter and DuckDuckGo behind one search that falls over to the next ready engine.                                                                                                                     |
| Speech on every desktop              | "we need to have stuff that works on macOS, Windows, and Linux ... the Apple-first thing where they don't have to download anything, but also possibly other ways": Apple speech, or Parakeet v3 anywhere. The shell interface is in [the voice contract](../voice-contract.md). |
| Hints hold back                      | "We should strengthen it so that it doesn't give away the answer immediately and tries to hold off on it and make the user think." The shared teaching rules now say to point at where to look and ask, never to hand over the missing step.                                     |
| Handwriting                          | "build the handwriting thing next. I think that will be very nice." A Type and Write switch on one pad. Each send is the whole pad; the tutor gets a cropped picture only of new handwriting, and only when its model sees pictures.                                             |
| A writing page that feels like paper | "Make sure that this is an amazing writing feeling, super native ... if you scribble, it goes away." Extras picked: lasso and move, colours and a marker, pinch to zoom.                                                                                                         |

Chosen first and then kept by the owner at review: MathLive for typed formula lines, perfect-freehand for drawing strokes, and strokes kept as points (x, y, pressure, pen) on a page 1000 units wide. Chosen without asking, and named here so they can be revisited: the tutor keeping only the newest picture of a pad, older showings of a visual being read only, and very long strokes thinned to 2000 points.

## What was built

| Slice                                            | What it gives                                                                                                                                                                                                             |
| ------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Skeleton, connect, every provider                | The engine as a sidecar, sign in for every pi-ai provider, the tutor's model picked per provider.                                                                                                                         |
| Styled chat, managed chat                        | Lead lines, LaTeX, cards, attention levels and named blocks.                                                                                                                                                              |
| Material and reading                             | PDFs read into a map of ideas with a live reading card.                                                                                                                                                                   |
| Probing, lessons, coming back                    | Probing questions, lessons with the map moment, a welcome back with Up next.                                                                                                                                              |
| Sources and web search                           | Quoted, checked cards from Wikipedia, arXiv, the learner's PDFs and the whole web.                                                                                                                                        |
| Voice                                            | Live words and sums worked out while talking.                                                                                                                                                                             |
| Phone and iPhone                                 | Pairing by QR, the phone reaches the Mac's engine over iroh; runs in the iPhone simulator.                                                                                                                                |
| Reflection, juice, earlier chats, map mid lesson | The tutor proposes changes to its own teaching; celebrations; past chats; the map as a visual.                                                                                                                            |
| Workspace                                        | Code in nearly any language (see [workspace code](workspace-code.md)), and the pad: typed formula lines, handwriting, a writing page with scribble to erase, hold to straighten, lasso, marker, zoom and finger gestures. |

## Dropped along the way

| Try                                                      | Why it was dropped                                                                                                                                                                               |
| -------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| The shell keeping credentials                            | A round trip for every save and refresh; pi-ai already owns a credential store.                                                                                                                  |
| Reading streams with fetch                               | WebKit held back the newest bytes, so the screen ran one update behind; streams use EventSource.                                                                                                 |
| A see through marker blended with the paper on dark mode | The page canvas is transparent, so blending had nothing to mix with; a lighter tint keeps light ink readable.                                                                                    |
| A pad send carrying only what changed                    | An empty list meant both "unchanged" and "removed", so deleted work came back when the pad opened again; each send is now the whole pad, and the engine and the chat card work out what changed. |
| One stroke list without pens                             | The marker and an accent colour needed a pen per stroke, so the protocol stroke became `{ pen, points }`.                                                                                        |

## Open

- Nothing tried on real devices: a Pencil on an iPad (latency, palm rejection, the hold to straighten timing), a real iPhone (needs a signing team), the microphone in the app, MathLive's keyboard on a phone.
- On a phone the writing page is about 370 by 195 px; a full screen writing view may be wanted.
- Windows and Linux builds were not compiled; Linux voice needs libasound2-dev.
- Brave, Tavily and Exa were built from their documented APIs and tested with fakes, never with a real key.
- The engine binary is 89 MB; the bundled providers could be trimmed.
- Lesson conversations do not survive a restart; a stopped lesson resumes from its brief.
- A model without pictures shows Type only, with nothing saying why Write is missing. Ink already on the page still sends; the tutor is told it changed and asks the learner to type it.
- Old pad pictures are found by the wording of the tutor's note and replaced in place; tracking them per pad where the context is built would drop that coupling.
- A pad's unsent work lives in one browser's storage, so two devices can show different drafts, and old draft keys are never removed.
- Follow up PRs the owner agreed to: a kind field on each visual instead of exclusive optional keys, commands that name a showing by message id (removing the read only stopgap), and the engine making the handwriting picture. Each needs saved conversations migrated.
