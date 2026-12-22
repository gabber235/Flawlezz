import 'package:material_ui/material_ui.dart';
import 'package:visual_kit/visual_kit.dart' show StagePalette;

typedef Exchange = ({int order, String request, String reply});

enum LessonPhase { ready, sending, connecting, writing, interrupted, blocked }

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
    this.tutorFirst = false,
  });

  final String payment;
  final List<Exchange> exchanges;
  final LessonPhase phase;
  final TextEditingController draft;
  final VoidCallback send, reconnect, leave;
  final String? notice;
  final bool tutorFirst;

  @override
  State<LessonStage> createState() => _LessonStageState();
}

class _LessonStageState extends State<LessonStage> {
  int? past;
  bool open = false;

  @override
  Widget build(BuildContext context) {
    final colors = StagePalette.of(context);
    final latest = widget.exchanges.lastOrNull;
    final current =
        widget.exchanges.where((e) => e.order == past).firstOrNull ?? latest;
    final reviewing = current != latest;
    final paper = BoxDecoration(
      color: colors.isNight ? colors.skyBottom : Colors.white,
      borderRadius: BorderRadius.circular(22),
      boxShadow: [
        BoxShadow(
          color: colors.ink.withValues(alpha: .16),
          offset: const Offset(0, 4),
        ),
      ],
    );
    return Scaffold(
      backgroundColor: colors.isNight ? colors.skyTop : colors.skyBottom,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= 900;
            final compact = box.maxHeight < 420;
            final notebook = open
                ? _notebook(colors, paper, current, wide)
                : null;
            return Padding(
              padding: EdgeInsets.all(
                compact
                    ? 6
                    : wide
                    ? 26
                    : 12,
              ),
              child: Column(
                children: [
                  if (box.maxHeight >= 210 || open)
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Leave lesson',
                          onPressed: widget.leave,
                          icon: const Icon(Icons.arrow_back_rounded),
                        ),
                        Expanded(
                          child: Text(
                            widget.payment,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: colors.ink),
                          ),
                        ),
                        if (latest != null)
                          TextButton.icon(
                            onPressed: () {
                              FocusScope.of(context).unfocus();
                              setState(() => open = !open);
                            },
                            icon: Icon(
                              open ? Icons.close : Icons.menu_book_rounded,
                            ),
                            label: Text(open ? 'Close' : 'Notebook'),
                          ),
                      ],
                    ),
                  if (!compact) const SizedBox(height: 12),
                  Expanded(
                    child: Row(
                      children: [
                        if (wide || !open)
                          Expanded(
                            child: Column(
                              children: [
                                Expanded(
                                  child: DecoratedBox(
                                    decoration: paper,
                                    child: _Page(
                                      key: ValueKey(current?.order),
                                      current: current,
                                      tutorFirst: widget.tutorFirst,
                                      wide: wide,
                                      compact: compact,
                                    ),
                                  ),
                                ),
                                SizedBox(height: compact ? 6 : 16),
                                ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxHeight:
                                        box.maxHeight * (compact ? .52 : .35),
                                  ),
                                  child: SingleChildScrollView(
                                    child: reviewing
                                        ? TextButton.icon(
                                            onPressed: () =>
                                                setState(() => past = null),
                                            icon: const Icon(Icons.last_page),
                                            label: const Text('Back to latest'),
                                          )
                                        : _controls(colors, paper, compact),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (notebook != null && wide) ...[
                          const SizedBox(width: 20),
                          SizedBox(width: 320, child: notebook),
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
    );
  }

  Widget _notebook(
    StagePalette colors,
    BoxDecoration paper,
    Exchange? current,
    bool wide,
  ) {
    final latest = widget.exchanges.lastOrNull;
    return DecoratedBox(
      decoration: paper,
      child: ListView.separated(
        padding: const EdgeInsets.all(12),
        itemCount: widget.exchanges.length,
        separatorBuilder: (_, _) => const Divider(),
        itemBuilder: (context, index) {
          final turn = widget.exchanges[index];
          return TextButton(
            style: TextButton.styleFrom(alignment: Alignment.centerLeft),
            onPressed: () => setState(() {
              past = turn == latest ? null : turn.order;
              if (!wide) open = false;
            }),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Turn ${turn.order + 1}${turn == current ? '   •   On stage' : ''}',
                  style: TextStyle(color: colors.inkSoft),
                ),
                const SizedBox(height: 6),
                if (turn.request.isNotEmpty)
                  Text(
                    turn.request,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: colors.lilacInk),
                  ),
                Text(
                  turn.reply,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: colors.ink),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _controls(StagePalette colors, BoxDecoration paper, bool compact) {
    final first = widget.exchanges.isEmpty;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.notice != null)
          Semantics(
            liveRegion: true,
            child: Text(widget.notice!, style: TextStyle(color: colors.ink)),
          ),
        if (widget.phase == LessonPhase.blocked) ...[
          TextField(
            readOnly: true,
            controller: widget.draft,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Unsent draft'),
          ),
          FilledButton(
            onPressed: widget.leave,
            child: const Text('Choose a connection'),
          ),
          const Text('Your draft will open in a new lesson.'),
        ] else if (widget.phase == LessonPhase.ready)
          Container(
            decoration: paper,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: widget.draft,
                    minLines: 1,
                    maxLines: compact ? 1 : 3,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => widget.send(),
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      hintText: first ? 'Your request' : 'Your answer',
                    ),
                  ),
                ),
                ValueListenableBuilder(
                  valueListenable: widget.draft,
                  builder: (context, value, _) => IconButton.filled(
                    tooltip: first ? 'Send request' : 'Send answer',
                    style: IconButton.styleFrom(
                      backgroundColor: colors.gold,
                      foregroundColor: colors.onGold,
                      disabledBackgroundColor: colors.ink.withValues(alpha: .1),
                    ),
                    onPressed: value.text.trim().isEmpty ? null : widget.send,
                    icon: const Icon(Icons.arrow_upward_rounded),
                  ),
                ),
              ],
            ),
          )
        else if (widget.phase == LessonPhase.interrupted)
          TextButton.icon(
            onPressed: widget.reconnect,
            icon: const Icon(Icons.refresh),
            label: const Text('Reconnect'),
          )
        else
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(switch (widget.phase) {
              LessonPhase.sending => 'Sending…',
              LessonPhase.connecting => 'Checking lesson…',
              _ => 'Tutor is writing…',
            }, style: TextStyle(color: colors.inkSoft)),
          ),
      ],
    );
  }
}

class _Page extends StatelessWidget {
  const _Page({
    super.key,
    required this.current,
    required this.tutorFirst,
    required this.wide,
    required this.compact,
  });
  final Exchange? current;
  final bool wide, compact, tutorFirst;

  @override
  Widget build(BuildContext context) {
    final colors = StagePalette.of(context);
    return SizedBox.expand(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(
          compact
              ? 12
              : wide
              ? 52
              : 22,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (current case final turn? when turn.request.isNotEmpty) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.edit_outlined,
                        size: 19,
                        color: colors.lilacInk,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          turn.request,
                          style: TextStyle(
                            color: colors.lilacInk,
                            fontSize: wide ? 20 : 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: compact ? 12 : 26),
                ],
                Text(
                  current == null
                      ? tutorFirst
                            ? 'Opening your lesson…'
                            : 'What would you like to learn?'
                      : current!.reply.isEmpty
                      ? '…'
                      : current!.reply,
                  style: TextStyle(
                    fontFamily: 'packages/visual_kit/Fredoka',
                    fontWeight: FontWeight.w500,
                    fontSize: compact
                        ? 21
                        : wide
                        ? 38
                        : 26,
                    height: 1.24,
                    color: colors.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
