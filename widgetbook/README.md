# Widgetbook

The design round for the main screen (the chat with a lesson running) sits under **Main screen**: three directions in `lib/main_screen/`, each with the same projectile motion lesson.

- **A. Margin**: the tutor writes serif prose with no bubble, the learner's turns sit right behind a gold rule, the visual is a figure in the text column, and a desktop shows the lesson outline on the left.
- **B. Pinned stage**: the visual leaves the stream and stays pinned (across the top on a phone, a whole pane on a desktop) beside compact bubbles on neutral chrome.
- **C. Spotlight**: the screen is the stage's sky; earlier turns shrink to a quiet transcript, the current question is set large, and a voice dock with the live transcript leads.

`SHOT_DIR=/some/folder flutter test test/main_screen_test.dart` writes a PNG of each direction in light and dark, on a phone and a desktop.

The catalogue of the visual kit (`packages/visual_kit`): every part and both scenes, in the dark (night stage) and light (daylight) themes, on a phone held sideways, a phone held upright and a desktop. Pick the theme and the viewport in the addon panel.

```sh
flutter run -d linux   # from this folder
flutter test           # every use case builds and runs in every theme and viewport
```
