import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'composition/network/book.dart';
import 'composition/network/diagram.dart';
import 'equations.dart';
import 'question_choice.dart';
import 'question_number.dart';
import 'question_order.dart';
import 'study.dart';

/// A choice, ordering, numeric answer or invitation to investigate a network.
@immutable
class StudyQuestion {
  const StudyQuestion({
    required this.kind,
    required this.prompt,
    this.options = const [],
    this.unit,
    this.setup,
    this.diagram,
  }) : assert(
         kind == 'choice' ||
             kind == 'order' ||
             kind == 'number' ||
             (kind == 'diagram' && diagram != null) ||
             (kind == 'network' && setup != null),
       );

  final String kind, prompt;
  final NetworkSetup? setup;
  final TutorDiagram? diagram;

  /// What there is to pick or to order. Each is one line, and no two are equal.
  final List<String> options;

  /// What a number is counted in, such as "km".
  final String? unit;

  // The tutor's ask_question tool (backend/convex/tools.ts) has the same limits.
  static const maxPrompt = 600, maxOption = 200, maxOptions = 6, maxUnit = 20;

  /// Reads an untrusted map, or returns null when it is not a question that
  /// can be shown whole. Fields that the kind has no use for are dropped, so
  /// equal questions stay equal.
  static StudyQuestion? tryParse(Object? source) {
    if (source is! Map) return null;
    final kind = source['kind'];
    final prompt = switch (source['prompt']) {
      final String text => text.trim(),
      _ => '',
    };
    if (prompt.isEmpty || prompt.length > maxPrompt) return null;
    switch (kind) {
      case 'diagram':
        final diagram = TutorDiagram.parse(source);
        return diagram == null
            ? null
            : StudyQuestion(kind: 'diagram', prompt: prompt, diagram: diagram);
      case 'network':
        final setup = NetworkSetup.values.asNameMap()[source['setup']];
        if (setup == null) return null;
        return StudyQuestion(kind: 'network', prompt: prompt, setup: setup);
      case 'number':
        final unit = source['unit'];
        if (unit is! String?) return null;
        final line = _line(unit ?? '');
        if (line.length > maxUnit) return null;
        return StudyQuestion(
          kind: 'number',
          prompt: prompt,
          unit: line.isEmpty ? null : line,
        );
      case 'choice' || 'order':
        final raw = source['options'];
        if (raw is! List || raw.length < 2 || raw.length > maxOptions) {
          return null;
        }
        final options = <String>[];
        for (final item in raw) {
          final option = item is String ? _line(item) : '';
          if (option.isEmpty ||
              option.length > maxOption ||
              options.contains(option)) {
            return null;
          }
          options.add(option);
        }
        return StudyQuestion(
          kind: kind as String,
          prompt: prompt,
          options: List.unmodifiable(options),
        );
      default:
        return null;
    }
  }

  static String _line(String text) =>
      text.trim().replaceAll(RegExp(r'\s+'), ' ');

  @override
  bool operator ==(Object other) =>
      other is StudyQuestion &&
      other.kind == kind &&
      other.prompt == prompt &&
      other.unit == unit &&
      other.setup == setup &&
      other.diagram == diagram &&
      listEquals(other.options, options);

  @override
  int get hashCode =>
      Object.hash(kind, prompt, unit, setup, diagram, Object.hashAll(options));
}

/// A question on the lesson page. It only ever writes to [draft], as the
/// first line of the answer, and reads its own state back from there. Sending
/// stays with the composer, and everything else the learner typed is kept.
class QuestionPanel extends StatelessWidget {
  const QuestionPanel({
    required this.question,
    required this.draft,
    required this.enabled,
    this.editNumber,
    super.key,
  });
  final StudyQuestion question;
  final TextEditingController draft;
  final VoidCallback? editNumber;

  /// Whether the answer can still change. The draft shows either way.
  final bool enabled;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      // Another question or another draft starts with clean controls.
      final key = ValueKey((question, draft));
      final size = switch (box.maxWidth) {
        < 300 => 21.0,
        < 480 => 25.0,
        _ => 31.0,
      };
      final style = Study.of(context)
          .title(question.prompt.length > 100 ? size * .8 : size)
          .copyWith(height: 1.24);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text.rich(tutorSpan(question.prompt, style)),
          ),
          SizedBox(height: box.maxWidth < 480 ? 18 : 24),
          switch (question.kind) {
            'network' || 'diagram' => const SizedBox.shrink(),
            'choice' => QuestionChoice(
              key: key,
              options: question.options,
              draft: draft,
              enabled: enabled,
            ),
            'order' => QuestionOrder(
              key: key,
              options: question.options,
              draft: draft,
              enabled: enabled,
            ),
            _ => QuestionNumber(
              key: key,
              unit: question.unit,
              draft: draft,
              edit: editNumber,
              enabled: enabled,
            ),
          },
        ],
      );
    },
  );
}
