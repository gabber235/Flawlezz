// The other main screens, in the look and with the ideas of the Blend lesson
// screen: the map of a subject, the first run, and the settings.
import 'package:learner_ui/composition/experiments.dart';
import 'package:learner_ui/sign_in.dart';
import 'package:material_ui/material_ui.dart';
import 'package:visual_kit/visual_kit.dart' show StagePalette;
import 'package:widgetbook/widgetbook.dart';

import 'connection.dart';
import 'first_run.dart';
import 'home.dart';
import 'lesson.dart';
import 'library.dart';
import 'map.dart';
import 'memory.dart';
import 'settings.dart';
import 'sign_in.dart';

/// A screen: its name, and each of its frames by name.
typedef AppScreen = ({String name, List<(String, Widget Function())> frames});

final List<AppScreen> screens = [
  (
    name: 'Tutor home',
    frames: [
      for (final frame in HomeFrame.values)
        (frame.name, () => HomePreview(frame, key: ValueKey(frame))),
    ],
  ),
  (
    name: 'Study library',
    frames: [
      for (final frame in LibraryFrame.values)
        (frame.name, () => LibraryPreview(frame, key: ValueKey(frame))),
    ],
  ),
  (
    name: 'Tutor memory',
    frames: [
      for (final frame in MemoryFrame.values)
        (frame.name, () => MemoryPreview(frame, key: ValueKey(frame))),
    ],
  ),
  (
    name: 'Lesson workbench',
    frames: [
      for (final experiment in Experiment.values)
        (
          experiment.name,
          () => Builder(
            builder: (context) => MaterialApp(
              key: ValueKey(experiment),
              debugShowCheckedModeBanner: false,
              theme: learnerTheme(StagePalette.of(context)),
              home: experiment.build(),
            ),
          ),
        ),
    ],
  ),
  (
    name: 'Typed lesson',
    frames: [
      for (final frame in LessonFrame.values)
        (frame.name, () => LessonPreview(frame, key: ValueKey(frame))),
    ],
  ),
  (
    name: 'Model connection',
    frames: [
      for (final frame in ConnectionFrame.values)
        (
          frame.name,
          () => Builder(builder: (context) => connectionFrame(context, frame)),
        ),
    ],
  ),
  (
    name: 'Sign in',
    frames: [
      ('a Email', () => const SignInFrame()),
      ('b Sending', () => const SignInFrame(busy: true)),
      ('c Code', () => const SignInFrame(sent: true)),
      (
        'd Expired',
        () => const SignInFrame(
          sent: true,
          error:
              'That code is invalid or expired. Try again or request a new code.',
        ),
      ),
    ],
  ),
  (
    name: 'Map',
    frames: [
      for (final moment in MapMoment.values)
        (mapNames[moment]!, () => MapFrame(moment, key: ValueKey(moment))),
    ],
  ),
  (
    name: 'First run',
    frames: [
      for (final step in FirstRun.values)
        (firstRunNames[step]!, () => FirstRunFrame(step, key: ValueKey(step))),
    ],
  ),
  (
    name: 'Settings',
    frames: [
      for (final view in SettingsView.values)
        (settingsNames[view]!, () => SettingsFrame(view, key: ValueKey(view))),
    ],
  ),
];

/// The Widgetbook category: one component per screen, one use case per frame.
WidgetbookCategory screensCategory() => WidgetbookCategory(
  name: 'Screens',
  children: [
    for (final screen in screens)
      WidgetbookComponent(
        name: screen.name,
        useCases: [
          for (final (name, build) in screen.frames)
            WidgetbookUseCase(name: name, builder: (_) => build()),
        ],
      ),
  ],
);
