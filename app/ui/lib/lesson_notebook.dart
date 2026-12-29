import 'package:material_ui/material_ui.dart';

import 'equations.dart';
import 'home_palette.dart';
import 'lesson.dart' show Exchange;
import 'lesson_ink.dart';
import 'study.dart';
import 'sources.dart';

/// Every turn of the lesson on one thread, opened at the one on stage.
class LessonNotebook extends StatefulWidget {
  const LessonNotebook({
    super.key,
    required this.exchanges,
    required this.current,
    required this.choose,
  });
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
        color: s.dark ? const Color(0xff272240) : s.panel,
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
                first: index == 0,
                last: index == rows.length - 1,
                current: turn.order == widget.current?.order,
                choose: () => widget.choose(turn),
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
    required this.first,
    required this.last,
    required this.current,
    required this.choose,
  });
  final Exchange turn;
  final bool first, last, current;
  final VoidCallback choose;

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    final base = DefaultTextStyle.of(context).style;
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
                  Wrap(
                    spacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text('Turn ${turn.order + 1}', style: study.title(17)),
                      if (current)
                        Text(
                          last ? 'Latest' : 'Reviewing',
                          style: base.copyWith(
                            fontSize: 14,
                            color: study.secondary,
                          ),
                        ),
                    ],
                  ),
                  if (turn.request.isNotEmpty) ...[
                    const SizedBox(height: 7),
                    Text(
                      turn.request,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: base.copyWith(
                        fontFamily: Study.hand,
                        fontSize: 16,
                        height: 1.3,
                        color: study.lavender,
                      ),
                    ),
                  ],
                  if (turn.reply.isNotEmpty || turn.question != null) ...[
                    const SizedBox(height: 5),
                    Text.rich(
                      tutorSpan(
                        [
                          if (turn.reply.isNotEmpty)
                            SourcedText(turn.reply).text,
                          if (turn.question case final question?)
                            question.prompt,
                        ].join(' ').replaceAll(RegExp(r'\s+'), ' '),
                        base.copyWith(
                          fontSize: 15.5,
                          height: 1.4,
                          color: study.secondary,
                        ),
                        compact: true,
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
