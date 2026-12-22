# Flawlezz learner

Run from this directory with the two public origins of the same Convex deployment:

```sh
flutter pub get
flutter run -d linux --dart-define=CONVEX_URL=http://127.0.0.1:3210 --dart-define=CONVEX_SITE_URL=http://127.0.0.1:3211
```

Replace `linux` with `macos`, `windows` or an iOS simulator ID. Loopback HTTP is for debug builds only. For a hosted deployment use the HTTPS `.convex.cloud` and `.convex.site` origins respectively. Never put secrets in build defines. See [backend setup](../backend/README.md) for email delivery or local `AUTH_LOG_CODES`.

Linux needs libsecret development files visible to pkg-config and an unlocked Secret Service keyring. Apple builds use Keychain (the non-shared macOS keychain); Windows uses the secure storage plugin’s native store.

The app exchanges a six-digit code for Better Auth’s `set-auth-token`, stores only this bearer per site, and checks `auth:me` with a fresh Convex JWT on sign-in and restart. Sign-out revokes the session before clearing the device. If the server can’t be reached, retry sign-out when online.

After sign-in the app loads saved provider hints, the latest trial and the lesson logging preference. The logging switch saves immediately. A personal key is sent to Convex for encrypted storage. Saving it checks its shape only. An invite starts a budgeted trial. Neither path calls a model.

The connected screen is the handoff for lessons. `Connections.providers` exposes the available values for `lessons:start`. Let the learner choose who pays before starting. Use `Auth.jwt()` to get a fresh token for a stream or reconnect. Never cache the JWT or put an API key in device storage.

Run `flutter test` here for injected HTTP and storage fixtures. In Widgetbook, open **Screens → Sign in** and **Screens → Model connection** for the shared forms. Run `flutter test test/catalogue_test.dart --plain-name 'Model connection'` there for phone and desktop fixtures in both themes.
