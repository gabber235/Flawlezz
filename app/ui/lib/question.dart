import 'package:material_ui/material_ui.dart';

import 'composition/network/book.dart';
import 'composition/network/diagram.dart';
import 'equations.dart';
import 'question_number.dart';
import 'study.dart';

/// A number to work out, or an invitation to investigate a network or drawing.
/// Everything else the tutor asks is plain text. There are no answers to pick
/// from: reasoning towards one is the learning.
@immutable
class StudyQuestion {
  const StudyQuestion({
    required this.kind,
    required this.prompt,
    this.unit,
    this.setup,
    this.diagram,
  }) : assert(
         kind == 'number' ||
             (kind == 'diagram' && diagram != null) ||
             (kind == 'network' && setup != null),
       );

  final String kind, prompt;
  final NetworkSetup? setup;
  final TutorDiagram? diagram;

  /// What a number is counted in, such as "km".
  final String? unit;

  // The tutor's ask_question tool (backend/convex/tools.ts) has the same limits.
  static const maxPrompt = 600, maxUnit = 20;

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
      other.diagram == diagram;

  @override
  int get hashCode => Object.hash(kind, prompt, unit, setup, diagram);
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
