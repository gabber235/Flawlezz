import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import 'equations.dart';
import 'lesson_key.dart';
import 'question_answer.dart';
import 'question_ink.dart';
import 'study.dart';

const _then = ' → ';
const _gap = 10.0;

/// Reads a line that names every one of [left] once, as this panel writes it.
List<String>? _readOrder(String line, List<String> left) {
  if (left.length == 1) return line == left.first ? left : null;
  for (final option in left) {
    if (!line.startsWith('$option$_then')) continue;
    final rest = _readOrder(line.substring(option.length + _then.length), [
      for (final other in left)
        if (other != option) other,
    ]);
    if (rest != null) return [option, ...rest];
  }
  return null;
}

/// Slips on a thread, moved by dragging or with their arrows. Every move goes
/// into the draft. An order that needs no move takes the button below it.
class QuestionOrder extends StatefulWidget {
  const QuestionOrder({
    super.key,
    required this.options,
    required this.draft,
    required this.enabled,
  });
  final List<String> options;
  final TextEditingController draft;
  final bool enabled;

  @override
  State<QuestionOrder> createState() => _QuestionOrderState();
}

class _QuestionOrderState extends State<QuestionOrder> {
  late final slot = AnswerSlot(
    widget.draft,
    (line) => _readOrder(line, widget.options) != null,
  );
  late List<String> order = widget.options;
  bool tied = false;

  @override
  void initState() {
    super.initState();
    _read();
    widget.draft.addListener(_changed);
  }

  @override
  void dispose() {
    widget.draft.removeListener(_changed);
    super.dispose();
  }

  void _changed() => setState(_read);

  /// Follows an order in the draft. Without one the slips stay where they are.
  void _read() {
    final line = slot.answer?.trim();
    tied = line != null;
    if (line != null && line != order.join(_then)) {
      order = _readOrder(line, widget.options)!;
    }
  }

  void _use() => slot.put(order.join(_then));

  void _move(int from, int to) {
    if (!widget.enabled || from == to) return;
    final next = [...order];
    next.insert(to, next.removeAt(from));
    order = next;
    _use();
  }

  void _step(int from, int to) {
    final item = order[from];
    _move(from, to);
    SemanticsService.sendAnnouncement(
      View.of(context),
      '$item, ${to + 1} of ${order.length}',
      Directionality.of(context),
    );
  }

  Widget _item(int index, {bool lifted = false}) => _Item(
    key: ValueKey(order[index]),
    text: order[index],
    index: index,
    count: order.length,
    tied: tied,
    lifted: lifted,
    step: widget.enabled ? _step : null,
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      // The page around this follows its own scrolling, not that of a list
      // that always fits.
      NotificationListener<Notification>(
        onNotification: (notice) =>
            notice is ScrollNotification || notice is ScrollMetricsNotification,
        child: ReorderableListView.builder(
          shrinkWrap: true,
          primary: false,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          buildDefaultDragHandles: false,
          itemCount: order.length,
          onReorderItem: _move,
          proxyDecorator: (_, index, lift) => Material(
            type: MaterialType.transparency,
            child: MediaQuery.disableAnimationsOf(context)
                ? _item(index, lifted: true)
                : AnimatedBuilder(
                    animation: lift,
                    builder: (_, child) => Transform.rotate(
                      angle: .014 * lift.value,
                      child: child,
                    ),
                    child: _item(index, lifted: true),
                  ),
          ),
          itemBuilder: (_, index) => _item(index),
        ),
      ),
      const SizedBox(height: 4),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: LessonKey(
          onPressed: widget.enabled && !tied ? _use : null,
          icon: Icons.check_rounded,
          label: tied ? 'Added to answer' : 'Add to answer',
        ),
      ),
    ],
  );
}

class _Item extends StatefulWidget {
  const _Item({
    super.key,
    required this.text,
    required this.index,
    required this.count,
    required this.tied,
    required this.lifted,
    required this.step,
  });
  final String text;
  final int index, count;
  final bool tied, lifted;
  final void Function(int from, int to)? step;

  @override
  State<_Item> createState() => _ItemState();
}

class _ItemState extends State<_Item> {
  final up = FocusNode(), down = FocusNode();

  bool get first => widget.index == 0;
  bool get last => widget.index == widget.count - 1;

  @override
  void didUpdateWidget(_Item old) {
    super.didUpdateWidget(old);
    // The arrow in use goes dead at either end. Its partner takes the focus.
    final next = first && up.hasFocus
        ? down
        : last && down.hasFocus
        ? up
        : null;
    if (next == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) next.requestFocus();
    });
  }

  @override
  void dispose() {
    up.dispose();
    down.dispose();
    super.dispose();
  }

  Widget _arrow(
    Study study,
    IconData icon,
    String way,
    FocusNode node,
    int? to,
  ) {
    final step = widget.step;
    return IconButton(
      focusNode: node,
      tooltip: 'Move ${widget.text} $way',
      onPressed: step == null || to == null
          ? null
          : () => step(widget.index, to),
      constraints: const BoxConstraints.tightFor(width: 48, height: 48),
      padding: EdgeInsets.zero,
      style: ButtonStyle(
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? study.muted.withValues(alpha: .4)
              : study.ink,
        ),
        side: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.focused)
              ? BorderSide(color: study.gold, width: 3)
              : null,
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: Icon(icon, size: 22),
    );
  }

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    final free = widget.step != null;
    final words = ReorderableDelayedDragStartListener(
      index: widget.index,
      enabled: free,
      child: Semantics(
        container: true,
        label: '${widget.index + 1} of ${widget.count}',
        child: Text.rich(
          tutorSpan(
            widget.text,
            DefaultTextStyle.of(context).style.copyWith(
              fontSize: readsLarge(context) ? 20 : 18,
              height: 1.35,
              color: free ? study.ink : study.muted,
            ),
          ),
        ),
      ),
    );
    final grip = ReorderableDragStartListener(
      index: widget.index,
      enabled: free,
      child: MouseRegion(
        cursor: free ? SystemMouseCursors.grab : MouseCursor.defer,
        child: SizedBox.square(
          dimension: 44,
          child: Icon(
            Icons.drag_indicator_rounded,
            size: 22,
            color: study.muted.withValues(alpha: free ? 1 : .4),
          ),
        ),
      ),
    );
    final arrows = [
      _arrow(
        study,
        Icons.arrow_upward_rounded,
        'up',
        up,
        first ? null : widget.index - 1,
      ),
      _arrow(
        study,
        Icons.arrow_downward_rounded,
        'down',
        down,
        last ? null : widget.index + 1,
      ),
    ];
    return Stack(
      children: [
        if (!widget.lifted)
          PositionedDirectional(
            start: 0,
            top: 0,
            bottom: 0,
            width: OrderThread.width,
            child: ExcludeSemantics(
              child: OrderThread(
                place: widget.index + 1,
                last: last,
                tied: widget.tied,
                gap: _gap,
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsetsDirectional.only(
            start: OrderThread.width + 8,
            bottom: _gap,
          ),
          child: PaperSlip(
            rise: widget.lifted ? 8 : 4,
            child: LayoutBuilder(
              builder: (context, box) {
                final room = box.maxWidth - 44 - 96 - 8;
                return room >= MediaQuery.textScalerOf(context).scale(120)
                    ? Padding(
                        padding: const EdgeInsetsDirectional.only(end: 4),
                        child: Row(
                          children: [
                            grip,
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                child: words,
                              ),
                            ),
                            const SizedBox(width: 4),
                            ...arrows,
                          ],
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                            child: words,
                          ),
                          Row(children: [grip, const Spacer(), ...arrows]),
                        ],
                      );
              },
            ),
          ),
        ),
      ],
    );
  }
}
