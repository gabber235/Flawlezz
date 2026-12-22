import 'package:material_ui/material_ui.dart';

import 'conversation.dart';
import 'equations.dart';
import 'lesson_key.dart';
import 'observatory.dart';
import 'study.dart';

class HomeStage extends StatefulWidget {
  const HomeStage({
    super.key,
    required this.payment,
    required this.turns,
    required this.draft,
    required this.proposal,
    required this.send,
    required this.start,
    required this.connections,
    this.history,
    this.memory,
    this.library,
    this.notice,
    this.retry,
    this.manual,
    this.retryStart = false,
    this.retryReply = false,
  });

  final String payment;
  final List<Turn> turns;
  final TextEditingController draft;
  final Proposal? proposal;
  final ValueChanged<String>? send;
  final VoidCallback? start,
      history,
      memory,
      library,
      connections,
      retry,
      manual;
  final String? notice;
  final bool retryStart, retryReply;

  @override
  State<HomeStage> createState() => _HomeStageState();
}

class _HomeStageState extends State<HomeStage> {
  final scroll = ScrollController();

  @override
  void didUpdateWidget(HomeStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Keep the opening question in view when its plan arrives below it.
    if (widget.turns.length <= 1 && widget.notice == null) return;
    if ((widget.turns != oldWidget.turns ||
            widget.proposal != oldWidget.proposal ||
            widget.notice != oldWidget.notice) &&
        (!scroll.hasClients || scroll.position.extentAfter < 80)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scroll.hasClients) scroll.jumpTo(scroll.position.maxScrollExtent);
      });
    }
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Study.of(context);
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= 940;
            final compact = box.maxHeight < 460;
            final inset = wide ? 40.0 : 18.0;
            return Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: wide ? 1130 : 700),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: inset),
                  child: Column(
                    children: [
                      if (box.maxHeight > 240)
                        _header(s, compact, box.maxWidth),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, space) {
                            final first = widget.turns.length <= 1;
                            final conversation = Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (final (index, turn)
                                    in widget.turns.indexed)
                                  if (turn.text.isNotEmpty)
                                    _turn(s, turn, index == 0, wide, compact),
                                if (widget.notice case final notice?)
                                  Semantics(
                                    liveRegion: true,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 14,
                                      ),
                                      child: Text(
                                        notice,
                                        style: TextStyle(
                                          fontSize: 17,
                                          color: s.muted,
                                        ),
                                      ),
                                    ),
                                  ),
                                if (widget.retry != null)
                                  FilledButton(
                                    onPressed: widget.retry,
                                    child: Text(
                                      widget.retryStart
                                          ? 'Retry Start'
                                          : widget.retryReply
                                          ? 'Retry reply'
                                          : 'Reconnect',
                                    ),
                                  ),
                                if (widget.manual != null)
                                  TextButton(
                                    onPressed: widget.manual,
                                    child: const Text(
                                      'Enter a lesson directly',
                                    ),
                                  ),
                              ],
                            );
                            final plan = widget.proposal;
                            final art = ClipRRect(
                              borderRadius: BorderRadius.circular(24),
                              child: const Observatory(),
                            );
                            final content = Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (!wide &&
                                    first &&
                                    plan == null &&
                                    !compact &&
                                    !widget.retryStart) ...[
                                  Center(
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 440,
                                      ),
                                      child: art,
                                    ),
                                  ),
                                  const SizedBox(height: 26),
                                ],
                                conversation,
                                if (plan != null)
                                  _plan(
                                    s,
                                    plan,
                                    first && !wide && space.maxHeight > 520
                                        ? art
                                        : null,
                                  ),
                              ],
                            );
                            return SingleChildScrollView(
                              controller: scroll,
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: space.maxHeight,
                                ),
                                child: Padding(
                                  padding: EdgeInsets.symmetric(
                                    vertical: compact ? 6 : 20,
                                  ),
                                  child: wide && first && !compact
                                      ? Row(
                                          children: [
                                            Expanded(child: art),
                                            const SizedBox(width: 56),
                                            Expanded(child: content),
                                          ],
                                        )
                                      : Align(
                                          alignment: first
                                              ? Alignment.center
                                              : Alignment.topCenter,
                                          child: ConstrainedBox(
                                            constraints: const BoxConstraints(
                                              maxWidth: 700,
                                            ),
                                            child: content,
                                          ),
                                        ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      if (!widget.retryStart) _composer(s, compact),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _header(Study s, bool compact, double width) {
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final stacked = width < 650 && !compact;
    final labels = scale <= 1.15 && (!compact || width > 620);
    final full = width >= 940 && labels;
    final identity = Row(
      children: [
        if (full || (stacked && width >= 360 && scale <= 1.2))
          const Wordmark()
        else
          const FoldedBird(size: 34),
        SizedBox(width: full ? 18 : 8),
        Expanded(
          child: Text(
            widget.payment,
            textAlign: stacked ? TextAlign.end : TextAlign.start,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: s.muted, fontSize: 14),
          ),
        ),
      ],
    );
    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final (icon, label, action) in [
          (Icons.local_library_outlined, 'Library', widget.library),
          (Icons.history_rounded, 'History', widget.history),
          (Icons.auto_stories_outlined, 'Memory', widget.memory),
          (Icons.tune_rounded, 'Connections', widget.connections),
        ])
          if (full)
            TextButton.icon(
              icon: Icon(icon),
              label: Text(label),
              onPressed: action,
            )
          else if (!labels)
            IconButton(
              tooltip: label,
              onPressed: action,
              icon: Icon(icon, size: 22),
            )
          else
            Flexible(
              flex: label.length,
              child: Tooltip(
                message: label,
                excludeFromSemantics: true,
                child: TextButton(
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.symmetric(horizontal: stacked ? 2 : 8),
                    foregroundColor: s.ink,
                  ),
                  onPressed: action,
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: width < 360 ? 13 : 15),
                  ),
                ),
              ),
            ),
      ],
    );
    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? 0 : 8),
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [identity, actions],
            )
          : Row(
              children: [
                Expanded(child: identity),
                actions,
              ],
            ),
    );
  }

  Widget _turn(Study s, Turn turn, bool first, bool wide, bool compact) {
    if (turn.speaker == Speaker.learner) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.only(left: 30, top: 8, bottom: 18),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: s.blush,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Text(
            turn.text,
            style: TextStyle(
              fontFamily: Study.hand,
              fontSize: 17,
              color: s.ink,
            ),
          ),
        ),
      );
    }
    final style = first && turn.text.length < 150
        ? s.title(
            compact
                ? 23
                : wide
                ? 36
                : 29,
          )
        : TextStyle(color: s.ink, fontSize: wide ? 21 : 19, height: 1.42);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: turn.streaming || !turn.text.contains(r'$')
          ? Text(turn.text, style: style)
          : Text.rich(tutorSpan(turn.text, style)),
    );
  }

  Widget _plan(Study s, Proposal plan, Widget? art) {
    final send = widget.send;
    return ValueListenableBuilder(
      valueListenable: widget.draft,
      builder: (context, value, _) {
        final canSuggest = send != null && value.text.trim().isEmpty;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: s.sheet,
                border: Border.all(color: s.line),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(color: s.line, offset: const Offset(0, 4)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (art != null)
                    SizedBox(
                      height: 172,
                      child: ClipRect(
                        child: FittedBox(
                          fit: BoxFit.cover,
                          alignment: const Alignment(0, -.4),
                          child: SizedBox(width: 400, height: 225, child: art),
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(19, 17, 19, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          spacing: 16,
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'Suggested lesson',
                              style: TextStyle(
                                color: s.accent,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (plan.minutes case final duration?)
                              Text(
                                '${duration.toString().replaceFirst(RegExp(r'\.0$'), '')} min',
                                style: TextStyle(color: s.muted, fontSize: 15),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(plan.pick.title, style: s.title(26)),
                        const SizedBox(height: 6),
                        Text(
                          plan.pick.why,
                          style: TextStyle(
                            color: s.ink,
                            fontSize: 17,
                            height: 1.32,
                          ),
                        ),
                        if (plan.scope case final scope?)
                          Padding(
                            padding: const EdgeInsets.only(top: 5),
                            child: Text(
                              scope,
                              style: TextStyle(color: s.muted, fontSize: 15),
                            ),
                          ),
                        if (plan.id != null) ...[
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 12,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              LessonKey(
                                label: 'Start',
                                icon: Icons.play_arrow_rounded,
                                tone: KeyTone.accent,
                                onPressed: widget.start,
                              ),
                              if ((plan.minutes ?? 0) > 5)
                                TextButton(
                                  onPressed: canSuggest
                                      ? () => send(
                                          'I only have 5 minutes. Can we shorten this?',
                                        )
                                      : null,
                                  child: const Text('Only 5 minutes?'),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (plan.alternatives.isNotEmpty) const SizedBox(height: 14),
            for (final other in plan.alternatives)
              TextButton(
                style: TextButton.styleFrom(
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 6,
                  ),
                ),
                onPressed: canSuggest
                    ? () => send('Let’s try ${other.title} instead.')
                    : null,
                child: Row(
                  children: [
                    const Icon(Icons.alt_route_rounded, size: 22),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          text: other.title,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                          children: [
                            TextSpan(
                              text: '\n${other.why}',
                              style: TextStyle(
                                fontSize: 15,
                                height: 1.35,
                                color: s.muted,
                                fontWeight: FontWeight.normal,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _composer(Study s, bool compact) {
    final send = widget.send;
    return Container(
      constraints: const BoxConstraints(maxWidth: 700),
      margin: EdgeInsets.only(top: 6, bottom: compact ? 4 : 18),
      padding: const EdgeInsets.fromLTRB(18, 6, 6, 6),
      decoration: BoxDecoration(
        color: s.sheet,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: s.muted.withValues(alpha: .45)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: widget.draft,
              minLines: 1,
              maxLines: compact ? 1 : 3,
              textInputAction: TextInputAction.send,
              onSubmitted: send,
              style: TextStyle(color: s.ink, fontSize: 17),
              decoration: InputDecoration.collapsed(
                hintText: 'Message your tutor…',
                hintStyle: TextStyle(color: s.muted),
              ),
            ),
          ),
          const SizedBox(width: 6),
          ValueListenableBuilder(
            valueListenable: widget.draft,
            builder: (context, value, _) => FilledButton(
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 18),
              ),
              onPressed: send == null || value.text.trim().isEmpty
                  ? null
                  : () => send(value.text),
              child: const Text('Send'),
            ),
          ),
        ],
      ),
    );
  }
}

class LessonEntrance extends StatelessWidget {
  const LessonEntrance({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      builder: (_, value, child) => Opacity(
        opacity: value,
        child: Transform.scale(scale: .94 + .06 * value, child: child),
      ),
      child: child,
    );
  }
}
