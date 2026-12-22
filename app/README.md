# Flawlezz learner

Choose **Try an offline lesson** on the sign-in screen to measure a tree from its shadow. The three questions, hints and notebook work without an account or provider. Closing the lesson discards the answers. The sample is also available when the server origins are missing or secure storage is unavailable.

## Connect a tutor

Run from this directory with the two public origins of the same Convex deployment.

```sh
flutter pub get
flutter run -d linux --dart-define=CONVEX_URL=http://127.0.0.1:3210 --dart-define=CONVEX_SITE_URL=http://127.0.0.1:3211
```

Replace `linux` with `macos`, `windows` or an iOS simulator ID. Loopback HTTP is for debug builds only. For a hosted deployment use the HTTPS `.convex.cloud` and `.convex.site` origins respectively. Never put secrets in build defines. See [backend setup](../backend/README.md) for email delivery or local `AUTH_LOG_CODES`.

Linux needs libsecret development files visible to pkg-config and an unlocked Secret Service keyring. Apple builds use Keychain (the non-shared macOS keychain); Windows uses the secure storage plugin’s native store.

The app exchanges a six-digit code for Better Auth’s `set-auth-token`, stores this bearer per site in secure storage, and checks `auth:me` with a fresh Convex JWT on sign-in and restart. Sign-out revokes the session before clearing the device. If the server can’t be reached, retry sign-out when online.

After sign-in the app loads saved provider hints, the latest trial and the lesson logging preference. The logging switch saves immediately. A personal key is sent to Convex for encrypted storage. Saving it checks its shape only. Connections shows just the last four characters. Replace a key there or remove it after confirmation. An invite starts a budgeted trial. Neither path calls a model.

Choose a hosted trial or personal key to open home. A new greeting uses that connection, as do home replies and lessons. The app remembers the choice for this account, site and deployment. If that payer is unavailable, choose again. The app never switches to another key automatically.

Home subscribes to `home:messages` and `home:next` together. Send free text or tap an alternative to ask for a revised proposal. **Start** calls `home:startLesson` with the home thread and proposal ID. The app saves the pair before sending, so **Retry Start** checks the same lesson after a lost response or restart. A changed proposal requires another confirmation. The tutor opens the lesson. If home is unavailable, **Enter a lesson directly** opens a blank draft and **Send request** starts a manual lesson.

**History** reopens a saved lesson with its original provider. **Memory** lets you edit notes, your goal and exam date, inspect the ideas you have practised and choose whether extra model calls find relevant notes. Returning from either view keeps the current home draft.

Home and lessons typeset completed dollar-delimited equations. Wide formulas scroll horizontally. On desktop, Enter sends an answer and Shift+Enter adds a line. Escape closes the notebook or returns to the latest turn.

Open **Notebook** to revisit an exchange, then **Back to latest** to continue. Reconnect reads the same thread. If the tutor failed or stopped responding, an explicit retry can ask the server to finish the saved turn. A reply already running or complete is left alone. If a send response is lost, the app checks for the message before restoring an unsent draft. If a trial ends, runs out or a key is missing, choose a connection to carry the rejected draft into a new lesson. Review and send it explicitly. Drafts stay in memory and clear on ordinary leave or sign-out.

`LessonSession` accepts an optional `openingTopic` to prefill the request, or a `threadId` to watch an existing lesson with its original provider. After a thread starts, secure storage holds its ID and original provider scoped to the site, deployment and account ID. On restart the app checks `auth:me` before opening that thread, even after hours away. Returning from the background refreshes the subscription and keeps the draft in memory. Neither path starts a lesson or sends a message. Leaving, signing out, revocation or loss of thread access clears the reference. Temporary network failures allow reconnect. The notebook covers the latest page returned by `Lessons.watch`. Leaving stops the subscription and waits for pending writes before returning to the same home conversation or asking for a connection. A reply already scheduled on the server may still finish.

The app checks for an active lesson before touching home. Home saves its random visit key before `home:open` and records when the app first hides. Returning or restarting under an hour away uses the same key. At an hour away it generates a new key and clears the draft. If the OS kills the process without a hide event, the last open or resume time is the fallback. No conversation text is stored in secure storage.

Run `flutter test` here for injected HTTP and storage fixtures. In Widgetbook, open **Screens → Sign in**, **Screens → Model connection**, **Screens → Tutor home**, **Screens → Tutor memory** and **Screens → Typed lesson** for the shared forms. Run `flutter test test/catalogue_test.dart --plain-name 'Tutor home'` there for phone and desktop fixtures in both themes.

## Desktop preview

From the repository root run `app/tool/preview.sh` inside the development shell, or `devenv shell -- app/tool/preview.sh` from outside it on Linux. It builds for the current desktop OS using the two public EU development origins. It does not deploy the backend or publish a release. The manual [preview workflow](../.github/workflows/preview.yml) builds Linux, macOS and Windows artifacts for 14 days.

The archive, build details and SHA-256 checksums go in `app/build/preview/`. Check the details for the commit, tree status and platform requirements. A Linux archive marked `-nix` uses the build machine’s Nix store. Extract it and run `learner` inside the extracted folder. The macOS and Windows archives are for testing and have no distribution signature. The version and build number come from [pubspec.yaml](pubspec.yaml).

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

The test exports backend source into a temporary directory, starts a new loopback instance with a private home and database, and reads a log-only code in memory. It uses mock secure storage, a dummy key and `TUTOR_SCRIPT=1`. The test signs in through the form, saves a dummy key and negotiates a 20-minute plan down to five through the normal tutor tool. It checks one Start and one answer across resume, restart and History, the one-hour home boundary, a saved goal, draft retention and sign-out. Teardown stops the backend and deletes its data.
