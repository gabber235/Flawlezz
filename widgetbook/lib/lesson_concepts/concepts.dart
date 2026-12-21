// The lesson concepts: three different answers to how a lesson moment works
// and looks, each storyboarded over the same five beats of one moment.
import 'package:flutter/widgets.dart';
import 'package:widgetbook/widgetbook.dart';

import 'moment.dart';
import 'notebook.dart';
import 'state_blend.dart';
import 'state_lesson.dart';
import 'state_notebook.dart';
import 'state_tape.dart';
import 'tape.dart';
import 'trail.dart';
import 'typed_demo.dart';

export 'moment.dart' show Beat, beatNames;
export 'state_lesson.dart' show Turn, turnNames;

/// A concept: its name and the screen it shows at each beat.
typedef LessonConcept = ({String name, Widget Function(Beat beat) frame});

final List<LessonConcept> lessonConcepts = [
  (name: 'Tape', frame: (beat) => TapeFrame(beat, key: ValueKey(beat))),
  (name: 'Notebook', frame: (beat) => NotebookFrame(beat, key: ValueKey(beat))),
  (name: 'Trail', frame: (beat) => TrailFrame(beat, key: ValueKey(beat))),
];

/// Tape and Notebook again, on a real and abstract lesson, and the blend of
/// the two that came out of it.
typedef StateConcept = ({String name, Widget Function(Turn turn) frame});

final List<StateConcept> stateConcepts = [
  (
    name: 'Tape, hard and soft state',
    frame: (turn) => StateTapeFrame(turn, key: ValueKey(turn)),
  ),
  (
    name: 'Notebook, hard and soft state',
    frame: (turn) => StateNotebookFrame(turn, key: ValueKey(turn)),
  ),
  (
    name: 'Blend, hard and soft state',
    frame: (turn) => StateBlendFrame(turn, key: ValueKey(turn)),
  ),
];

/// The Widgetbook category: one component per concept, one use case per beat.
WidgetbookCategory lessonConceptsCategory() => WidgetbookCategory(
  name: 'Lesson concepts',
  children: [
    WidgetbookComponent(
      name: 'Typed lesson',
      useCases: [
        WidgetbookUseCase(
          name: 'First probe',
          builder: (_) => const TypedDemo(),
        ),
        WidgetbookUseCase(
          name: 'Interrupted reply',
          builder: (_) => const TypedDemo(interrupt: true),
        ),
      ],
    ),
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
    for (final concept in stateConcepts)
      WidgetbookComponent(
        name: concept.name,
        useCases: [
          for (final turn in Turn.values)
            WidgetbookUseCase(
              name: turnNames[turn]!,
              builder: (_) => concept.frame(turn),
            ),
        ],
      ),
  ],
);
