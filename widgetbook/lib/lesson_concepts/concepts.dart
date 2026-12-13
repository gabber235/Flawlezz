// The lesson concepts: three different answers to how a lesson moment works
// and looks, each storyboarded over the same five beats of one moment.
import 'package:flutter/widgets.dart';
import 'package:widgetbook/widgetbook.dart';

import 'moment.dart';
import 'notebook.dart';
import 'tape.dart';
import 'trail.dart';

export 'moment.dart' show Beat, beatNames;

/// A concept: its name and the screen it shows at each beat.
typedef LessonConcept = ({String name, Widget Function(Beat beat) frame});

final List<LessonConcept> lessonConcepts = [
  (name: 'Tape', frame: (beat) => TapeFrame(beat, key: ValueKey(beat))),
  (name: 'Notebook', frame: (beat) => NotebookFrame(beat, key: ValueKey(beat))),
  (name: 'Trail', frame: (beat) => TrailFrame(beat, key: ValueKey(beat))),
];

/// The Widgetbook category: one component per concept, one use case per beat.
WidgetbookCategory lessonConceptsCategory() => WidgetbookCategory(
  name: 'Lesson concepts',
  children: [
    for (final concept in lessonConcepts)
      WidgetbookComponent(
        name: concept.name,
        useCases: [
          for (final beat in Beat.values)
            WidgetbookUseCase(
              name: beatNames[beat]!,
              builder: (_) => concept.frame(beat),
            ),
        ],
      ),
  ],
);
