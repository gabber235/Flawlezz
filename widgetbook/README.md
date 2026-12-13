# Widgetbook

The catalogue of the visual kit (`packages/visual_kit`): every part and both scenes, in the dark (night stage) and light (daylight) themes, on a phone held sideways, a phone held upright and a desktop. Pick the theme and the viewport in the addon panel.

```sh
flutter run -d linux   # from this folder
flutter test           # every use case builds and runs in every theme and viewport
```

## Lesson concepts

The category "Lesson concepts" (`lib/lesson_concepts/`) holds three answers to how a lesson moment works and looks. Each is a storyboard of the same five beats of one moment in the projectile lesson: the tutor asks where a 35° and a 55° throw land and holds the scene, hears the prediction, plays on, changes the scenario, and the learner looks back.

- **Tape**: one stage and one tape. The voice mark is the tape's head, your words print on it, and a thread runs from each word the tutor picked up to the thing it changed. Looking back is sliding the tape; the stage rewinds.
- **Notebook**: the stage, and beside it a page of findings the tutor keeps: a still, what was found, how it came up, with your own words in your hand.
- **Trail**: nothing but the world. Words are written into the scene, and looking back widens the view over a meadow that still holds every earlier throw.

The scene is drawn with the kit's own parts and the stakes are real grabbables. What the kit does not do yet is mocked here and marked in the code: holding a part until the learner predicts, threads from heard words to scene objects, stills of earlier states, and several scenes on one backdrop.

Tape and Notebook are also built for a longer and more abstract lesson, "Hard state vs soft state" (`state_*.dart`), in five turns: the first two seconds while the scene is still being drawn, a prediction by voice at a sender crash, half an answer with the tutor pointing at the part that was skipped, a confused learner and a reworded question with a new view, and a look back over seven scene states. The network scene is one function of plain data (`Net`), and `NetGeo` gives the screen around it the same positions, so a thread can end on the slider or the timeout clock.

**Blend** (`state_blend.dart`) is what came out of that comparison, on the same lesson. Live it is the tape: a full stage, one tutor line, the learner's words on a voice strip, and threads from the words the tutor picked up. What gets settled drops into a notebook as a finding card. The notebook stays closed while the lesson runs and pulls open to look back, as a pane beside the stage on a wide screen and a sheet from below on a tall one; it also lies open at the start, while the scene is drawn. Long threads fade over the scene and show fully only where they leave and arrive. On a tall stage the scene is laid out larger and scaled down, because the kit sizes a scene from the stage's height alone.

## Screens

The category "Screens" (`lib/screens/`) carries the Blend look and ideas over to the other main screens.

- **Map**: the tutor's own drawing of one subject, here a networking course. Regions the tutor grouped, places lit by how well they hold, a dotted plan that can change, a few connections with a word on them, and what is fading. Findings live on their place, and a place pulls open the way the notebook does. A lesson ends on the stage with the tutor's last words; the map takes over only when the learner moves on.
- **First run**: one screen connects a model with an invite code or an own API key. The voice model then downloads in the background while the tutor asks its first question, answered by typing; once the voice is there the rest is spoken, and each note the tutor makes about the learner appears on the stage with a thread from the words it came from.
- **Settings**: the model and key, voice in and out, how a right answer is marked, logs and sharing, and the list of what the tutor remembers, which the learner can fix.

The screens reuse the Blend frame's parts. The map is drawn in widgetbook; the kit has no map components yet.

`test/lesson_concepts_test.dart` renders every frame in both themes on a phone held upright, a phone held sideways and a desktop. Set `SHOT_DIR` to a folder to also get each render as a PNG.
