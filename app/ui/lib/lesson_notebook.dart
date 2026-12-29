import 'package:material_ui/material_ui.dart';

import 'copyable.dart';
import 'equations.dart';
import 'home_palette.dart';
import 'lesson.dart' show Answered, Exchange;
import 'lesson_ink.dart';
import 'lesson_key.dart';
import 'added_text.dart';
import 'picture.dart';
import 'study.dart';
import 'sources.dart';
import 'voice_text.dart';

/// Every turn of the lesson on one thread, opened at the one on stage.
class LessonNotebook extends StatefulWidget {
  const LessonNotebook({
    super.key,
    required this.exchanges,
    required this.current,
    required this.choose,
    this.wrapUp,
  });

  /// Ends the lesson, offered below the last turn.
  final VoidCallback? wrapUp;
  final List<Exchange> exchanges;
  final Exchange? current;
  final ValueChanged<Exchange> choose;

  @override
  State<LessonNotebook> createState() => _LessonNotebookState();
}

class _LessonNotebookState extends State<LessonNotebook> {
  final onStage = GlobalKey();

  @override
  void initState() {
    super.initState();
    _find(Duration.zero);
  }

  @override
  void didUpdateWidget(LessonNotebook old) {
    super.didUpdateWidget(old);
    if (old.current?.order != widget.current?.order) {
      _find(
        MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 260),
      );
    }
  }

  void _find(Duration duration) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final row = onStage.currentContext;
        if (row == null || !row.mounted) return;
        Scrollable.ensureVisible(
          row,
          alignment: .5,
          duration: duration,
          curve: Curves.easeOut,
        );
      });

  @override
  Widget build(BuildContext context) {
    final rows = widget.exchanges;
    final s = Study.of(context);
    return Container(
      decoration: BoxDecoration(
        color: s.dark && !s.board ? const Color(0xff272240) : s.panel,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: s.rim),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        primary: false,
        padding: const EdgeInsets.fromLTRB(6, 18, 12, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 0, 16),
              child: Semantics(
                header: true,
                child: Text('In this lesson', style: s.title(24)),
              ),
            ),
            for (final (index, turn) in rows.indexed)
              _Row(
                key: turn.order == widget.current?.order ? onStage : null,
                turn: turn,
                answer: rows.elementAtOrNull(index + 1),
                first: index == 0,
                last: index == rows.length - 1,
                current: turn.order == widget.current?.order,
                choose: () => widget.choose(turn),
              ),
            if (widget.wrapUp != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(40, 6, 0, 0),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: LessonKey(
                    onPressed: widget.wrapUp,
                    icon: Icons.check_rounded,
                    label: 'Wrap up',
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    super.key,
    required this.turn,
    required this.answer,
    required this.first,
    required this.last,
    required this.current,
    required this.choose,
  });
  final Exchange turn;

  /// The turn that holds what the learner said to this one.
  final Exchange? answer;
  final bool first, last, current;
  final VoidCallback choose;

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    final base = DefaultTextStyle.of(context).style;
    final asked = askedIn(turn);
    return Stack(
      children: [
        PositionedDirectional(
          start: 0,
          top: 0,
          bottom: 0,
          width: 40,
          child: TurnThread(first: first, last: last, current: current),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 40, bottom: 10),
          child: Semantics(
            selected: current,
            child: Copyable(
              text: () => tutorWords(turn),
              child: TextButton(
                onPressed: choose,
                style: TextButton.styleFrom(
                  alignment: AlignmentDirectional.centerStart,
                  padding: const EdgeInsets.fromLTRB(12, 15, 12, 14),
                  backgroundColor: current
                      ? study.lavender.withValues(alpha: .14)
                      : null,
                  foregroundColor: study.ink,
                  overlayColor: study.lavender,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (current && !(first && last))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          last ? 'Current' : 'Reviewing',
                          style: base.copyWith(
                            fontSize: 14,
                            color: study.secondary,
                          ),
                        ),
                      ),
                    // How the learner opened the lesson.
                    if (first && turn.answered) ...[
                      _said(study, base, turn),
                      const SizedBox(height: 7),
                    ],
                    if (asked.isNotEmpty)
                      Text.rich(
                        tutorSpan(
                          asked,
                          study.title(17).copyWith(height: 1.3),
                          compact: true,
                        ),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      )
                    else if (!first && turn.answered)
                      _said(study, base, turn),
                    if (answer case final answer? when answer.answered) ...[
                      const SizedBox(height: 6),
                      _said(study, base, answer),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _said(Study study, TextStyle base, Exchange turn) => Row(
    children: [
      if (turn.picture case final shown?)
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 10),
          child: LearnerPicture(shown, width: 56, height: 42, opens: false),
        ),
      Expanded(
        // Without words, what they added stands for the message.
        child: turn.request.isEmpty && turn.material != null
            ? Align(
                alignment: AlignmentDirectional.centerStart,
                child: AddedText(turn.material!),
              )
            : _hand(study, base, turn.request),
      ),
    ],
  );

  Widget _hand(Study study, TextStyle base, String text) => Text(
    text,
    maxLines: 2,
    overflow: TextOverflow.ellipsis,
    style: base.copyWith(
      fontFamily: Study.hand,
      fontSize: 16,
      height: 1.3,
      color: study.lavender,
    ),
  );
}

/// All the tutor said in a turn, its question included, as plain text.
String tutorWords(Exchange turn) => [
  if (turn.reply.isNotEmpty) spokenText(turn.reply),
  if (turn.question case final question?) ...[
    spokenText(question.prompt),
    for (final option in question.options) spokenText(option),
  ],
].join('\n\n');

/// What a turn is remembered by: its question, or else how it starts.
String askedIn(Exchange turn) {
  if (turn.question case final question?) return _flat(question.prompt);
  final text = SourcedText(turn.reply).text.trim();
  final last = text.split('\n\n').last;
  return _flat(RegExp(r'[?？؟]$').hasMatch(last) ? last : text);
}

String _flat(String text) => text.replaceAll(RegExp(r'\s+'), ' ').trim();
