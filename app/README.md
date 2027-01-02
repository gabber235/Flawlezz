# Flawlezz learner

Choose **Try a sample lesson** on the sign-in screen to measure a tree from its shadow. The three questions, hints and notebook work without an account or provider. Closing the lesson discards the answers. The sample is also available when the server origins are missing or secure storage is unavailable.

## Speak and listen

Speaking works on macOS, Windows, Linux and in the browser. In an installed app the words you see are written down on your device. In the browser a transcription service of your provider writes them down while you speak, which needs an OpenAI or OpenRouter key or hosted credit; with an Anthropic or Google key you type.

Choose **Talk to the tutor** on Home or **Think aloud** in a lesson. Fluid Speech Pro listens across supported languages automatically; on a Mac that needs macOS 15 or later. The first use may need a [model download](#speech-model-on-macos), 2.7 GB on [Windows and Linux](#speech-on-windows-and-linux), which shows how far it is, and time to prepare. If preparation takes a while, the microphone stays off until you tap again. Allow microphone access when macOS asks.

Take your time: silence never sends anything. **Over to you**, or Enter, stops the microphone and sends everything you said, including the last words. **Pause** keeps the words so that you can edit them, keep talking or choose **Send**. Turning to another app or page also stops the microphone and keeps the last words you said. The words of an answer you have not sent wait in its lesson on this device, also after you close Flawlezz. In an English reply, formulas are read aloud in words. **Discard** restores the text from before dictation. The reply to a spoken answer is read aloud by itself, also the opening of a lesson you planned by voice. **Stop** turns that off until you leave the screen or choose **Read replies aloud**. The app chooses a system voice based on the tutor’s text.

When the tutor model can hear, such as GPT 6.3 Astra, your recording goes along with your answer, so the tutor can go by what you said where the text is wrong. A line under **Listening** says where the audio goes. Words you delete before sending take their recording with them. The recording is removed from the server 15 minutes after it was uploaded and is not kept in logs. Other models get the text only.

## Look up sources

Ask the tutor to look up a topic on Home or in a lesson. For example, “Look up the circle of fifths and show me the sources.” The tutor can search the whole web, Wikipedia and Crossref with short topic queries. Web searches use the connected AI or hosted credit and cost about a cent each on OpenRouter. The tutor reads a short report and excerpts, not whole pages. Choose a cited title to open it in your browser.

## Work on the lesson desk

The sample and signed-in lessons open on the desk. The question pans and zooms with your drawing. Drag the bird to reposition the writing or double-tap it to reset its position. **Show whole drawing** brings both back into view. A new reply that would be out of sight comes to where you are looking, and the drawing stays put. Type your answer at the bottom. Open **Notebook** to revisit earlier turns. The back arrow leaves the lesson.

The sample starts with a drawing of the pole and both shadows at the same scale. Drag a measurement or draw your own construction. **Drawing actions → Duplicate** preserves an attempt and **New sketch** starts with a clean page. **Wrap up** shows the drawings together. The sample resets when you leave the lesson.

During a signed-in lesson, ask the tutor to draw a diagram. When it uses the drawing tool, its lines and labels appear together. Drag a label or use **Undo** to remove the tutor’s drawing. A new diagram keeps any earlier drawing with work on it. For packet routing, choose **Drawing actions → New network** on a sketch or accept a network the tutor offers.

Drawings of a signed-in lesson are kept in secure storage on this device and saved with your account, so they are there on your other devices too. A drawing you made offline is sent by itself once there is a connection, or when you open the lesson again. If it is too large for your account, the canvas says so and it stays on this device. If a drawing changed on two devices, you keep both. Signing out removes drawings from the device, except those your account doesn’t have yet. The tutor receives only what you send. To include one note, tap it and choose **Add note to reply**. Edit the draft before sending. On a computer, typing anywhere on the board continues the answer. Control or Command with Z, 0, plus or minus undoes, fits and zooms. A network offered by the tutor can share the same canvas with your sketches.

## Try the lesson workbench

Run `flutter run -d macos` here without server origins. Choose **Explore experiments** to send a packet, wire a circuit, drop a ball on a moving train, revise a sentence or draw a network. They use scripted help. Only the network desk keeps its drawings on this device. The circuit plays a quiet tone only after you choose **Listen**. Open **Screens → Lesson workbench** in Widgetbook for the same activities.

Start with **Send a packet**. Drag from the laptop’s socket to the server, then from the server to the database. Choose **Send** to watch the request and reply. **Show me** can build the relay route and send for you. Choose **Test a broken cable** to switch off one cable in a copy. Try a detour, or use **Show me** to see a route around the fault. Tap a cable to disable, enable or disconnect it. Use **Duplicate** to try your own change separately. **Wrap up** pulls back to show the drawings together. Open any of them to continue. The question mark opens a gesture guide.

In **Drop a ball on a train**, try changing viewpoints. Drag from the ball to sketch your prediction, then choose **Drop**. **Step aboard** changes your view of the same fall. Choose **Try braking**, drop the ball again and see how far it lands from the floor mark. **Try a ferry** lets you test the idea on the water. **Back to train** restores the train, including your pin and sketch.

In a signed-in lesson, a backend with `FLAWLEZZ_NETWORK_DESK=1` can offer **Open network**. When the tutor requests a fault, opening the desk keeps the original and applies the fault once. Choose **Add to reply** below the network, or in **Drawing actions** on a phone, to append a route summary to your draft. Send it yourself when ready. Drawings and notes remain local to the account and lesson. Secure storage can be unavailable or full. A warning means the work may be lost when you leave.

For the separate circuit demo in a signed-in build, first use a backend with the [scene functions](../backend/convex/scenes.ts) and checkpoint schema. Add `--dart-define=FLAWLEZZ_SCENES=true` to the connected run command below. Open **Circuit demo** in a started lesson. The help inside the demo is scripted. **Add reading to answer** copies the meter and dial into your draft. Review it before sending. The tutor does not receive a live feed of your experiment.

The app saves edits with the lesson. If another device has saved a different version, compare them before choosing which to keep. The app tries to keep unsent circuit changes in secure storage on this device. Reopen the circuit in the same lesson and account to recover them. Device storage can be locked or full, so wait for **Saved** before quitting. To roll back, build with `--dart-define=FLAWLEZZ_SCENES_READ_ONLY=true`. This takes precedence over editing and keeps saved benches viewable. Omit both flags to hide the bench and leave existing checkpoints untouched.

## Connect a tutor

Run from this directory with the two public origins of the same Convex deployment.

```sh
flutter pub get
flutter run -d linux --dart-define=CONVEX_URL=http://127.0.0.1:3210 --dart-define=CONVEX_SITE_URL=http://127.0.0.1:3211
```

Replace `linux` with `macos`, `windows` or an iOS simulator ID. Loopback HTTP is for debug builds only. For a hosted deployment use the HTTPS `.convex.cloud` and `.convex.site` origins respectively. Never put secrets in build defines. See [backend setup](../backend/README.md) for email delivery or local `AUTH_LOG_CODES`.

Linux needs libsecret development files visible to pkg-config and an unlocked Secret Service keyring. An iPhone uses its Keychain. A Mac keeps the sign-in in the Keychain and everything else in a file in the learner’s own Library folder, so that macOS asks for the password only once after an update ([why](lib/mac_store.dart)); Windows uses the secure storage plugin’s native store.

The app exchanges a six-digit code for Better Auth’s `set-auth-token`, stores this bearer per site in secure storage, and checks `auth:me` with a Convex JWT on sign-in and restart. Calls share one JWT in memory for up to four minutes. A rejected or refreshed connection asks for a new one. Sign-out revokes the session before clearing the device. If the server can’t be reached, retry sign-out when online.

After sign-in the app loads saved provider hints, the latest trial and the lesson logging preference. The logging switch saves immediately. A personal key is sent to Convex for encrypted storage. Saving it checks its shape only. Connections shows just the last four characters. Replace a key there or remove it after confirmation. An invite starts a budgeted trial. Neither path calls a model.

Sign-in resumes an active lesson first. Otherwise, a single usable connection opens tutor home directly, including a personal key. With several connections the app uses the saved choice if available, or asks which to use. The greeting, replies and lessons use that connection. If a previously selected connection disappears and only one remains, the next visit uses the remaining one. Open the connection beside Flawlezz to check credit or switch providers. Switching asks for confirmation because it starts a new chat. **Manage connections** opens key, logging and credit settings and keeps the current draft. The book icon opposite opens **Notebook**, with Library, History and Memory. The paperclip adds pictures and documents to your message.

Home subscribes to `home:messages` and `home:next` together. Send free text or tap an alternative to ask for a revised proposal. **Start** calls `home:startLesson` with the home thread and proposal ID. The app saves the pair before sending, so **Try again** checks the same lesson after a lost response or restart. A changed proposal requires another confirmation. The tutor opens the lesson. If home is unavailable, **Start without a plan** opens a blank draft and **Send message** starts a manual lesson.

**History** reopens a saved lesson with its original provider. A lesson is named after its first message until you rename it, and once there are more than a few you can search their names. You can permanently delete a lesson there, including its conversation, drawings and pictures. Memory and Library texts stay unchanged, and saved model logs may still contain excerpts. **Memory** lets you edit notes, your goal and exam date, inspect the ideas you have practised, ask the tutor to review one of them or all that are due and choose whether extra model calls find relevant notes. Returning from either view keeps the current home draft.

## Stop a reply, or get past a failed one

While the tutor writes, **Stop** takes the place of **Send**. What was already written stays in the conversation, and you can write at once.

When a provider refuses, the app says why: the key, the credit, the model, too many requests or an outage. For the first three, **Manage connections** opens right there and keeps your draft. The backend sends the kind of refusal only, never the provider's own text. A trial shows only the last two.

A lost connection comes back by itself, after 2 seconds at first and at most 30. You can keep writing meanwhile. A refused access token is replaced once before the app asks you to sign in again.

## Change the text size

Adjust the size of all text in the app. Your setting is saved on this device. Use **Text size** in the Notebook menu on Home, or Cmd on a Mac and Ctrl elsewhere with plus, minus or zero. On a lesson’s desk those keys zoom the drawing and the writing instead.

## Copy what the tutor said

Right-click a message on Home, the tutor’s words in a lesson or a turn in the Notebook, and choose **Copy**. On a phone, press and hold. Formulas are copied as readable text.

## Study from your Library

Drop documents in a chat with your tutor, or choose **Choose documents** behind the paperclip. PDF, Word (`.docx`), PowerPoint (`.pptx`) and UTF-8 `.txt`, `.md` or `.markdown` files up to 100 MB work, at Home and in a lesson. Up to 10 pictures and documents go with one message. The app reads the text on this device, and nothing is sent before you send the message. Then the whole text is saved to your account, and for a PDF the file itself too.

You don't choose pages or check the text. The tutor gets the beginning of a document and decides what it needs: skim it, search it, read every page, look at pages as pictures, or index the whole document. A scanned PDF works too, because the tutor can look at its pages. A PDF with a password can't be opened.

Whatever you send is kept in the **Library**, under Notebook. Choose **Add files** there to keep documents without a message, or **Paste text** for text of at most 40,000 characters. Open something to read it, start a lesson with it or delete it, which deletes the file as well. The Library holds 300 documents and 30 million characters, and one document at most 3,000 pages.

A Word file keeps its headings, numbers, tables and formulas as plain text, split into parts at headings where it can. A PowerPoint file gives the text of each slide with its speaker notes. Pictures, charts and footnotes in these two are left out, and the tutor can't look at their pages. [PDFium](https://pub.dev/packages/pdfium_dart) reads PDFs and is downloaded, at a pinned checksum, during the build.

**Start lesson** starts a lesson with the connection shown on the page. What you write in the field above it becomes your first message in the new lesson, or the tutor starts the lesson if the field is empty. A pasted text goes to your AI provider in full on every turn, which can increase costs. Of a document only the parts the tutor reads go there. Removing something from the Library leaves what was already read in lessons you started. Model logs can also contain the text. You can turn off new logs in Connections.

Choose **From Library** behind the paperclip to send something you kept before. A lesson takes up to three pasted texts. Documents don't count.

## Show your tutor a picture

Add pictures to a message on Home or in a lesson, with or without words. On a computer you can also paste a screenshot, and on an iPhone take a photo. The app turns each one on this device into a JPEG of at most 1568 pixels on its longest side, which leaves out the place and time it was taken. It is uploaded when you send the message, and your AI provider receives it with the conversation. Tap a picture to see it large.

In a lesson, **Attach my drawing** adds everything on the open desk page, whichever part of it is on screen. It appears once you draw something. Your tutor only sees a drawing that you send.

## Answer a question

Questions are open. Reason in the answer line, or type a number where one is asked for. Revisit past questions in the Notebook without changing your current draft.

Home and lessons typeset completed dollar-delimited equations. Wide formulas scroll horizontally. On desktop, Enter sends an answer and Shift+Enter adds a line. Escape closes the notebook or returns to the latest turn.

Open **Notebook** to revisit an exchange, then **Back to current page** to continue. When the connection drops, Home and lessons keep trying by themselves, ever less often, and you can keep writing. **Reconnect** tries at once. Both read the same thread and send nothing again. If the tutor failed or stopped responding, **Try again** can ask the server to finish the saved turn. A reply already running or complete is left alone. If a send response is lost, the app checks for the message before restoring an unsent draft. If a trial ends, runs out or a key is missing, choose a connection to carry the rejected draft into a new lesson. Review and send it explicitly. The words of an unsent answer or Home message are kept in secure storage while they are typed or spoken, at most two seconds behind, and are back after the app was closed. A picture or text that goes along stays in memory only. Sending, finishing or deleting the lesson and signing out remove the words from the device.

`LessonSession` accepts an optional `openingTopic` to prefill the request, or a `threadId` to watch an existing lesson with its original provider. After a thread starts, secure storage holds its ID, title and original provider scoped to the site, deployment and account ID. On restart the app checks `auth:me` before opening that thread, even after hours away. Returning from the background refreshes the subscription and keeps the draft in memory. Neither path starts a lesson or sends a message. Leaving, signing out, revocation or loss of thread access clears the reference. Temporary network failures allow reconnect. The notebook covers the latest page returned by `Lessons.watch`.

**Wrap up** appears once you have answered. It shows your drawings and answers, with **Finish lesson** and **Keep going**. On a phone it is at the end of the Notebook when there is only a sketch. Finishing marks the lesson in History, removes it from **Resume lesson** on Home and starts a new home conversation. Answering in a finished lesson opens it again.

Leaving stops the subscription and waits for pending writes before returning to the same home conversation or asking for a connection. A reply already scheduled on the server may still finish.

The app checks for an active lesson before touching home. Home saves its random visit key before `home:open` and records when the app first hides. Returning or restarting under an hour away uses the same key. At an hour away it generates a new key and clears the draft. If the OS kills the process without a hide event, the last open or resume time is the fallback. Secure storage holds the unsent message but no transcript. A lesson without a suggested title uses the learner’s first message as its title. The last Home conversation stays in memory until sign-out, so returning from a lesson shows it at once.

Run `flutter test` here for injected HTTP and storage fixtures. In Widgetbook, open **Screens → Sign in**, **Screens → Model connection**, **Screens → Tutor home**, **Screens → Tutor memory**, **Screens → Study library** and **Screens → Typed lesson** for the shared forms. Run `flutter test test/catalogue_test.dart --plain-name 'Tutor home'` there for phone and desktop fixtures in both themes.

## Desktop preview

To keep access to the microphone across macOS rebuilds, use the same Apple Development identity and bundle identifier each time. The Runner target for Debug, Profile and Release reads the optional, Git-ignored [Signing.local.xcconfig](macos/Runner/Configs/Signing.local.xcconfig) alongside [AppInfo.xcconfig](macos/Runner/Configs/AppInfo.xcconfig). On a Mac with a development certificate, put these settings in that local file using the team ID from Xcode.

```xcconfig
DEVELOPMENT_TEAM = YOUR_TEAM_ID
CODE_SIGN_IDENTITY = Apple Development
```

Keep the Xcode signature when copying the app. Machines without the local file retain the ad hoc default.

From the repository root run `app/tool/preview.sh` inside the development shell, or `devenv shell -- app/tool/preview.sh` from outside it on Linux. It builds for the current desktop OS using the two public EU development origins. It does not deploy the backend or publish a release. The manual [preview workflow](../.github/workflows/preview.yml) builds these on Linux, macOS and Windows, with the installers below, and keeps them for 14 days.

The archive, build details and SHA-256 checksums go in `app/build/preview/`. Check the details for the commit, tree status and platform requirements. A Linux archive marked `-nix` uses the build machine’s Nix store. Extract it and run `learner` inside the extracted folder. The universal macOS preview requires macOS 14 or later, the oldest version FluidAudio supports. The macOS and Windows archives have no distribution signature. The version comes from [pubspec.yaml](pubspec.yaml), and the build number from the version.

## Releases and updates

An app that no package manager looks after updates itself, with [Velopack](https://velopack.io) on all three desktops. It looks at the latest releases on GitHub when it opens and every six hours, downloads a newer one and offers to restart at Home ([lib/updates_local.dart](lib/updates_local.dart)). Otherwise the newer one opens next time.

Only the installers can do this. [tool/installer.sh](tool/installer.sh) adds Velopack’s library and the address of the releases to the app that `tool/preview.sh` built. Without that library there is nothing to update with. So the `.zip` and `.tar.gz` archives never update themselves, and a package manager should use those.

[release-please](https://github.com/googleapis/release-please) keeps a release pull request open with the next version and its changelog, both from the commits on `main`: `fix:` raises the last number and `feat:` the middle one. It skips commits that only touch something the app does not contain, such as the backend ([release-please-config.json](../release-please-config.json)).

To release, merge that pull request. The [release workflow](../.github/workflows/release.yml) then tags the version, builds and packs on all three systems, [checks that an installed app updates itself](tool/update_test.sh) and publishes. **Merging it reaches people:** from then on every app that updates itself finds the new version.

When a build or check fails, the release stays a draft and nobody gets it. Run the failed jobs again, or run the workflow by hand with the tag. If the code needs a fix, delete the draft and merge the fix; the next version carries it.

Keep the files of the release as they are: the app needs `releases.<system>.json` and the `.nupkg` files.

**Signing.** The Mac app is signed with a certificate of our own, in the GitHub secrets `MAC_SIGNING_CERTIFICATE` and `MAC_SIGNING_PASSWORD`. Apple does not know it, so macOS still blocks the first opening. It makes every update the same app to macOS, which keeps its access to the microphone. With another certificate people are asked for the microphone once more. Windows releases are not signed.

An update is checked against the checksum in the release, not against a signature. Whoever can publish a release here can update everyone’s app.

## Run in a browser

The browser version is not hosted yet. To try it against a backend, name the address you serve it from in that backend's `WEB_ORIGINS` and run from `app`:

```sh
flutter build web --no-web-resources-cdn \
  --dart-define=CONVEX_URL=https://<deployment>.convex.cloud \
  --dart-define=CONVEX_SITE_URL=https://<deployment>.convex.site
```

Serve `build/web`. A microphone needs https or localhost, and only a debug build accepts a backend on localhost. PDFs are read by the copy of [PDF.js](https://mozilla.github.io/pdf.js/) in `web/pdfjs`. Tried in Chromium only.

## Speech on Windows and Linux

These use Fluid Speech Pro too, in full precision and through [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx) on the processor. The first time the app downloads 2.7 GB from Hugging Face and checks it against the sizes and hashes in [speech_model.dart](lib/speech_model.dart). An interrupted download continues on the next attempt. The model takes almost 3 GB of memory while in use and leaves after ten minutes of silence.

- **Linux** records with `parecord` and finds microphones with `pactl`, both from PulseAudio’s tools, which also work with PipeWire. Reading aloud uses `spd-say` from Speech Dispatcher.
- **Windows** needs microphone access for desktop apps in its privacy settings. Reading aloud uses the installed Windows voices.

`lib/sherpa.dart` copies the memory layout of the engine’s interface, so the engine’s version is pinned exactly. Compare that file with the engine’s `c-api.h` before moving to another version. To recognize a WAV file with the real model, see [local_speech_test.dart](tool/local_speech_test.dart).

Neither has been tried with a real microphone. On Linux a recording played into a virtual one went through a whole lesson turn. On Windows only recognition itself is checked, by the preview workflow.

## Speech model on macOS

Dictation on macOS 15 or later uses Fluid Speech Pro, which recognizes 25 European languages. Xcode fetches [FluidAudio](https://github.com/altic-dev/FluidAudio), the library that runs it, at the revision pinned in the Runner project. [Package.resolved](macos/Runner.xcworkspace/xcshareddata/swiftpm/Package.resolved) pins what FluidAudio depends on.

The model is not in the app bundle. When speech is first prepared, the app downloads 653 MB from Hugging Face. The [manifest](macos/Runner/FluidModelManifest.swift) pins the model revision and the size and SHA-256 of each file. The model is used only once every file matches. An interrupted download continues on the next attempt. A damaged file is downloaded again.

To skip the download on a development Mac, copy the model folder to this path. The app verifies it in the same way.

```text
~/Library/Application Support/Flawlezz/voice/fluid-speech-pro-coreml
```

**Credits.** Fluid Speech Pro by FluidVoice. Built on NVIDIA Parakeet TDT 0.6B v3 and Moondream Parakeet Ultra. The [model](https://huggingface.co/FluidVoice-Labs/fluid-speech-pro-coreml) is used unchanged under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). FluidAudio uses the Apache License 2.0. **About Flawlezz** shows these credits on a Mac, from [Credits.rtf](macos/Runner/Credits.rtf), and **Connections → Licenses** shows them everywhere, from [credits.dart](lib/credits.dart).

## Opt-in Flutter and local Convex regression

Run from the repository root on Linux or macOS with Git, tar, Bun, Node 22+, Flutter and a [Convex local backend binary](https://github.com/convex/convex-backend/releases/tag/precompiled-2026-12-17-eff3605) for your platform. The binary must support `keygen admin-key` and `--disable-beacon`. Use a trusted local Git ref containing the scripted tutor and atomic Start with the same locked dependencies as your checkout. The example uses the backend committed at `HEAD`.

```sh
bun install --frozen-lockfile --ignore-scripts
flutter pub get
cd app
export CONVEX_LOCAL_BACKEND="$HOME/.cache/convex/binaries/precompiled-2026-12-17-eff3605/convex-local-backend"
flutter test --no-pub --dart-define=BACKEND_REF=HEAD tool/home_convex_test.dart
```

Set `CONVEX_LOCAL_BACKEND` to the extracted executable if it lives elsewhere. With dependencies and the ref cached, only the last three commands are needed. Ordinary `flutter test` stays offline.

The test exports backend source into a temporary directory, starts a new loopback instance with a private home and database, and reads a log-only code in memory. It uses mock secure storage, a dummy key and `TUTOR_SCRIPT=1`. The test signs in through the form, saves a dummy key and negotiates a 20-minute plan down to five through the normal tutor tool. It checks one Start and one answer across resume, restart and History, the one-hour home boundary, a saved goal, draft retention and sign-out. It also drops successful save and start responses, checks that retries produce one book and one lesson, restores a number question with no surrounding text, reopens the lesson after deleting the book and finishes it. Teardown stops the backend and deletes its data.
