import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'lesson_ink.dart';
import 'lesson_key.dart';
import 'lesson_notebook.dart';
import 'lesson_page.dart';
import 'lesson_sheet.dart';
import 'question.dart';
import 'study.dart';

typedef Exchange = ({
  int order,
  String request,
  String reply,
  StudyQuestion? question,
});

enum LessonPhase { ready, sending, connecting, writing, interrupted, blocked }

/// A typed lesson as a notebook: one turn on the open page, the learner
/// writing at its foot, and every earlier turn a tap away.
class LessonStage extends StatefulWidget {
  const LessonStage({
    super.key,
    required this.payment,
    required this.exchanges,
    required this.phase,
    required this.draft,
    required this.send,
    required this.reconnect,
    required this.leave,
    this.notice,
    this.activity,
    this.tutorFirst = false,
    this.illustration,
    this.finished = false,
  });

  final String payment;
  final List<Exchange> exchanges;
  final LessonPhase phase;
  final TextEditingController draft;
  final VoidCallback send, reconnect, leave;
  final String? notice, activity;
  final bool tutorFirst;
  final Widget? Function(Exchange turn)? illustration;
  final bool finished;

  @override
  State<LessonStage> createState() => _LessonStageState();
}

class _LessonStageState extends State<LessonStage> {
  int? past;
  bool open = false;
  final answering = FocusNode();

  Exchange? get latest => widget.exchanges.lastOrNull;
  Exchange? get current =>
      widget.exchanges.where((e) => e.order == past).firstOrNull ?? latest;
  bool get reviewing => current != latest;

  bool get _unsent => widget.draft.text.trim().isNotEmpty;

  /// On a phone the keyboard would cover the reply that just arrived.
  static bool get _hasKeys => switch (defaultTargetPlatform) {
    TargetPlatform.linux ||
    TargetPlatform.macOS ||
    TargetPlatform.windows => true,
    _ => false,
  };

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_escape);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_escape);
    answering.dispose();
    super.dispose();
  }

  /// Escape closes the notebook, then goes back to the latest turn. It works
  /// wherever the focus is, because sending an answer drops it.
  bool _escape(KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape ||
        !(open || reviewing) ||
        !widget.draft.value.composing.isCollapsed ||
        ModalRoute.isCurrentOf(context) == false) {
      return false;
    }
    open ? _toggle() : _toLatest();
    return true;
  }

  void _toggle() {
    FocusScope.of(context).unfocus();
    setState(() => open = !open);
  }

  void _show(Exchange turn) =>
      setState(() => past = turn == latest ? null : turn.order);

  void _toLatest() => setState(() => past = null);

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (popped) return;
        if (open) {
          _toggle();
        } else if (reviewing) {
          _toLatest();
        } else {
          widget.leave();
        }
      },
      child: Scaffold(
        backgroundColor: study.paper,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) {
              final wide = box.maxWidth >= 900;
              final compact = box.maxHeight < 420;
              final notebook = open
                  ? LessonNotebook(
                      exchanges: widget.exchanges,
                      current: current,
                      choose: (turn) {
                        _show(turn);
                        if (!wide) setState(() => open = false);
                      },
                    )
                  : null;
              return Padding(
                padding: compact
                    ? const EdgeInsets.all(6)
                    : wide
                    ? const EdgeInsets.fromLTRB(28, 18, 28, 24)
                    : const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: Column(
                  children: [
                    if (box.maxHeight >= 210 || open) ...[
                      _bar(study, box.maxWidth),
                      SizedBox(height: compact ? 4 : 12),
                    ],
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (wide || !open)
                            Expanded(child: _sheet(study, box, compact)),
                          if (notebook != null && wide) ...[
                            const SizedBox(width: 24),
                            SizedBox(width: 336, child: notebook),
                          ],
                          if (notebook != null && !wide)
                            Expanded(child: notebook),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _bar(Study study, double width) => Row(
    children: [
      IconButton(
        tooltip: 'Leave lesson',
        onPressed: widget.leave,
        color: study.ink,
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        icon: const Icon(Icons.arrow_back_rounded),
      ),
      const SizedBox(width: 4),
      Expanded(
        child: Text(
          widget.payment,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: study.muted, fontSize: 15),
        ),
      ),
      if (latest != null) ...[
        const SizedBox(width: 8),
        // Large text takes the room of the payment first.
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: width - 90),
          child: LessonKey(
            onPressed: _toggle,
            icon: open ? Icons.close_rounded : Icons.menu_book_rounded,
            label: open ? 'Close' : 'Notebook',
          ),
        ),
      ],
    ],
  );

  Widget _sheet(Study study, BoxConstraints box, bool compact) {
    final turn = current;
    final working =
        widget.phase == LessonPhase.writing ||
        widget.phase == LessonPhase.connecting;
    return LessonSheet(
      order: turn?.order,
      under: turn == null ? 0 : widget.exchanges.indexOf(turn),
      child: Column(
        children: [
          Expanded(
            child: turn == null
                ? OpeningPage(
                    widget.tutorFirst
                        ? 'Opening your lesson…'
                        : 'What would you like to learn?',
                    compact: compact,
                  )
                : LessonPage(
                    key: ValueKey(turn.order),
                    turn: turn,
                    complete: reviewing || !working,
                    writing: !reviewing && working,
                    compact: compact,
                    answering: answering,
                    illustration: widget.illustration?.call(turn),
                    question: _question(turn),
                  ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: box.maxHeight * (compact ? .52 : .38),
            ),
            child: LayoutBuilder(
              builder: (context, page) => SingleChildScrollView(
                // A long notice must not push the answer line out of reach.
                reverse: true,
                padding: EdgeInsets.fromLTRB(
                  pageEdge(page.maxWidth, compact: compact),
                  compact ? 2 : 6,
                  pageEdge(page.maxWidth, compact: compact) - 4,
                  compact
                      ? 6
                      : isRoomy(page.maxWidth)
                      ? 22
                      : 14,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: turn == null ? double.infinity : 880,
                    ),
                    child: reviewing ? _review(turn!) : _foot(study, compact),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget? _question(Exchange turn) {
    final question = turn.question;
    if (question == null) return null;
    if (reviewing) {
      // A past question should never edit or echo the current answer.
      return TutorText(
        [
          question.prompt,
          for (final option in question.options) '• $option',
          if (question.unit case final unit?) 'Unit: $unit',
        ].join('\n'),
        complete: true,
        size: 19,
        question: 25,
      );
    }
    return QuestionPanel(
      question: question,
      draft: widget.draft,
      editNumber: answering.requestFocus,
      enabled: widget.phase == LessonPhase.ready,
    );
  }

  Widget _review(Exchange turn) {
    final at = widget.exchanges.indexOf(turn);
    return Row(
      children: [
        LessonKey(
          onPressed: at == 0 ? null : () => _show(widget.exchanges[at - 1]),
          icon: Icons.chevron_left_rounded,
          tooltip: 'Previous turn',
        ),
        const SizedBox(width: 8),
        LessonKey(
          onPressed: () => _show(widget.exchanges[at + 1]),
          icon: Icons.chevron_right_rounded,
          tooltip: 'Next turn',
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: LessonKey(
              onPressed: _toLatest,
              label: 'Back to latest',
              tone: KeyTone.accent,
            ),
          ),
        ),
      ],
    );
  }

  Widget _foot(Study study, bool compact) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (widget.notice case final notice?)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Semantics(
            liveRegion: true,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: study.blush,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Text(
                  notice,
                  style: TextStyle(
                    color: study.ink,
                    fontSize: 16,
                    height: 1.35,
                  ),
                ),
              ),
            ),
          ),
        ),
      switch (widget.phase) {
        LessonPhase.blocked => _blocked(study),
        LessonPhase.ready when widget.finished => Align(
          alignment: AlignmentDirectional.centerEnd,
          child: LessonKey(
            onPressed: widget.leave,
            label: 'Finish lesson',
            icon: Icons.check_rounded,
            tone: KeyTone.accent,
          ),
        ),
        LessonPhase.ready => _composer(study, compact),
        LessonPhase.interrupted => Align(
          alignment: AlignmentDirectional.centerStart,
          child: LessonKey(
            onPressed: widget.reconnect,
            icon: Icons.refresh_rounded,
            label: 'Reconnect',
            tone: KeyTone.accent,
          ),
        ),
        LessonPhase.sending => _status(study, 'Sending…'),
        LessonPhase.connecting => _status(study, 'Checking lesson…'),
        LessonPhase.writing => _status(
          study,
          widget.activity ?? 'Tutor is writing…',
        ),
      },
    ],
  );

  /// The pencil is here, unless it is on the page where the reply will start.
  Widget _status(Study study, String text) {
    final onPage =
        latest != null &&
        latest!.reply.isEmpty &&
        widget.phase != LessonPhase.sending;
    return SizedBox(
      height: 52,
      child: Row(
        children: [
          if (!onPage) ...[const WritingPencil(), const SizedBox(width: 12)],
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(
                text,
                style: TextStyle(color: study.muted, fontSize: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _blocked(Study study) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      // A lesson can also stop after the answer was sent.
      if (_unsent) ...[
        TextField(
          readOnly: true,
          controller: widget.draft,
          minLines: 1,
          maxLines: 2,
          style: TextStyle(
            fontFamily: Study.hand,
            fontSize: 18,
            color: study.accent,
          ),
          decoration: InputDecoration(
            labelText: 'Unsent draft',
            labelStyle: TextStyle(color: study.muted),
            enabledBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: study.line, width: 1.5),
            ),
          ),
        ),
        const SizedBox(height: 12),
      ],
      LessonKey(
        onPressed: widget.leave,
        label: 'Choose a connection',
        tone: KeyTone.accent,
      ),
      if (_unsent) ...[
        const SizedBox(height: 8),
        Text(
          'Your draft will open in a new lesson.',
          style: TextStyle(color: study.muted, fontSize: 16),
        ),
      ],
    ],
  );

  Widget _composer(Study study, bool compact) {
    final first = widget.exchanges.isEmpty;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CallbackShortcuts(
                bindings: {
                  const SingleActivator(LogicalKeyboardKey.enter, shift: true):
                      _newLine,
                },
                child: TextField(
                  controller: widget.draft,
                  focusNode: answering,
                  autofocus: _hasKeys,
                  minLines: 1,
                  maxLines: compact ? 2 : 5,
                  // A plain text keyboard keeps its Send key on a field that
                  // wraps. The multiline one replaces it with a line break.
                  keyboardType: TextInputType.text,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => widget.send(),
                  cursorColor: study.accent,
                  style: TextStyle(
                    fontFamily: Study.hand,
                    fontSize: 19,
                    height: 1.35,
                    color: study.accent,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.fromLTRB(2, 10, 2, 8),
                    border: InputBorder.none,
                    hintText: first ? 'Your request' : 'Your answer',
                    hintStyle: TextStyle(color: study.muted),
                  ),
                ),
              ),
              ListenableBuilder(
                listenable: answering,
                builder: (context, _) => SizedBox(
                  height: 8,
                  child: PenStroke(
                    color: answering.hasFocus ? study.accent : study.muted,
                    width: answering.hasFocus ? 3 : 1.8,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 14),
        ValueListenableBuilder(
          valueListenable: widget.draft,
          builder: (context, value, _) => LessonKey(
            tooltip: first ? 'Send request' : 'Send answer',
            onPressed: value.text.trim().isEmpty ? null : widget.send,
            icon: Icons.arrow_upward_rounded,
            tone: KeyTone.accent,
          ),
        ),
      ],
    );
  }

  void _newLine() {
    final value = widget.draft.value;
    final at = value.selection;
    if (!at.isValid) return;
    widget.draft.value = value
        .replaced(at, '\n')
        .copyWith(composing: TextRange.empty);
  }
}
