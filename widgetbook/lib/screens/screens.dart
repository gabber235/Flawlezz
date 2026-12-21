// The other main screens, in the look and with the ideas of the Blend lesson
// screen: the map of a subject, the first run, and the settings.
import 'package:flutter/widgets.dart';
import 'package:widgetbook/widgetbook.dart';

import '../tutor_home/home.dart';
import 'first_run.dart';
import 'map.dart';
import 'settings.dart';

/// A screen: its name, and each of its frames by name.
typedef AppScreen = ({String name, List<(String, Widget Function())> frames});

final List<AppScreen> screens = [
  (
    name: 'Tutor home',
    frames: [
      for (final fixture in HomeFixture.values)
        (fixture.label, () => TutorHome(fixture, key: ValueKey(fixture))),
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
