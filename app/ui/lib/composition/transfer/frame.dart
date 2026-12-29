import 'package:material_ui/material_ui.dart';

import '../../home_palette.dart';
import '../../lesson_key.dart';
import '../lesson_turn.dart';
import '../../study.dart';
import '../engine.dart';
import 'desk.dart';

/// Colors drawn on the scenes themselves, which stay at dusk in both themes.
abstract final class Dusk {
  static const night = Color(0xff221d43);
  static const deep = Color(0xff191635);
  static const mist = Color(0xffccc5e4);
  static const chalk = Color(0xff97ece4);
  static const gold = Color(0xffffd27b);
  static const lilac = Color(0xffc9b3ff);
}

/// Something the learner can say to the tutor.
typedef Ask = ({String label, VoidCallback onAsk});

/// The tutor's words, the shared scene, its controls and the learner's side of
/// the conversation, in that order at every width.
class DeskFrame extends StatelessWidget {
  const DeskFrame({
    super.key,
    required this.desk,
    required this.topic,
    required this.opening,
    required this.guidance,
    required this.scene,
    required this.controls,
    required this.asks,
    this.primaryAction,
    this.next,
    this.resolved = false,
    this.textLayout = false,
    this.maxWidth = 940,
    this.hasUndoTool = false,
    this.measures = const {},
    this.notes = const {},
  });

  final LessonDesk desk;
  final String topic, opening;
  final Widget guidance;
  final Widget scene;
  final List<Widget> controls;
  final List<Ask> asks;
  final Widget? primaryAction;
  final Widget? next;
  final bool resolved;
  final bool textLayout;
  final double maxWidth;
  final bool hasUndoTool;

  /// Readings the learner can put a gauge on, by name.
  final Map<String, Ref> measures;

  /// Added to the label of any gauge on a part, by the part's id.
  final Map<String, String> notes;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final gutter = box.maxWidth < 560 ? 16.0 : 28.0;
      Widget page(List<Widget> children) => Padding(
        padding: EdgeInsets.symmetric(horizontal: gutter),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      );
      final said = desk.said;
      final words = LessonTurn(
        topic: topic,
        roomy: box.maxWidth > 650,
        title: said.isEmpty ? opening : said.first,
        resolved: resolved && !desk.busy,
        next: desk.busy || desk.floorHeld ? null : next,
        detail: desk.notice != null
            ? Text(desk.notice!)
            : said.isEmpty
            ? guidance
            : said.length == 1
            ? const SizedBox.shrink()
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [for (final line in said.skip(1)) Text(line)],
              ),
      );
      final work = [
        scene,
        const SizedBox(height: 14),
        for (final control in controls) ...[
          control,
          const SizedBox(height: 12),
        ],
        _Gauges(
          desk: desk,
          measures: measures,
          notes: notes,
          asks: asks,
          primaryAction: primaryAction,
          hasUndoTool: hasUndoTool,
        ),
        const SizedBox(height: 28),
      ];
      // A question stays in view while its work scrolls, given the height.
      if (box.maxHeight < 560 ||
          MediaQuery.textScalerOf(context).scale(16) > 22) {
        return SingleChildScrollView(
          padding: const EdgeInsets.only(top: 14),
          child: page([words, const SizedBox(height: 14), ...work]),
        );
      }
      return Column(
        children: [
          if (textLayout && box.maxWidth > 650)
            SizedBox(height: ((box.maxHeight - 560) * .5).clamp(0, 180)),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: box.maxHeight * (next != null ? .46 : .36),
            ),
            child: SingleChildScrollView(
              reverse: true,
              padding: const EdgeInsets.only(top: 24, bottom: 20),
              child: page([words]),
            ),
          ),
          Expanded(child: SingleChildScrollView(child: page(work))),
        ],
      );
    },
  );
}

/// One place for follow-up questions. The learner can always interrupt a
/// reply, including while its next action is waiting on a gesture.
class _Reply extends StatelessWidget {
  const _Reply({required this.desk, required this.asks});
  final LessonDesk desk;
  final List<Ask> asks;

  @override
  Widget build(BuildContext context) {
    if (desk.busy) {
      return LessonKey(
        label: 'Stop',
        icon: Icons.stop_rounded,
        tooltip: desk.state == TutorState.waiting
            ? 'Waiting for you to finish. Stop this reply'
            : 'Stop this reply',
        onPressed: desk.interrupt,
      );
    }
    if (asks.length == 1) {
      return LessonKey(label: asks.single.label, onPressed: asks.single.onAsk);
    }
    return MenuAnchor(
      menuChildren: [
        for (final ask in asks)
          MenuItemButton(onPressed: ask.onAsk, child: Text(ask.label)),
      ],
      builder: (_, menu, _) => TextButton.icon(
        icon: const Icon(Icons.chat_bubble_outline_rounded),
        label: const Text('Ask'),
        onPressed: () => menu.isOpen ? menu.close() : menu.open(),
      ),
    );
  }
}

class _Gauges extends StatelessWidget {
  const _Gauges({
    required this.desk,
    required this.measures,
    required this.notes,
    required this.asks,
    required this.primaryAction,
    required this.hasUndoTool,
  });
  final Widget? primaryAction;
  final bool hasUndoTool;
  final List<Ask> asks;
  final Map<String, String> notes;
  final LessonDesk desk;
  final Map<String, Ref> measures;

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    final gauges = desk.session.parts.entries.where(
      (part) => part.value.kind == 'gauge@1',
    );

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ?primaryAction,
        if (desk.busy || asks.isNotEmpty) _Reply(desk: desk, asks: asks),
        if (!hasUndoTool && desk.canUndoMine)
          IconButton(
            tooltip: 'Undo my last change',
            onPressed: desk.undoMine,
            icon: const Icon(Icons.undo_rounded),
          ),
        if (desk.canUndoHelp)
          IconButton(
            tooltip: 'Undo the tutor’s change',
            onPressed: desk.undoHelp,
            icon: const Icon(Icons.history_rounded),
          ),
        for (final MapEntry(key: id, value: part) in gauges)
          Container(
            padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
            decoration: BoxDecoration(
              color: study.panel,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: study.rim),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text.rich(
                    TextSpan(
                      text:
                          '${desk.text(id, 'label')}'
                          '${switch (part.inputs['input']) {
                            Ref(:final part) when notes.containsKey(part) => ', ${notes[part]}',
                            _ => '',
                          }}: ',
                      style: TextStyle(color: study.secondary, fontSize: 15),
                      children: [
                        switch (desk.read(id, 'shown')) {
                          Problem(:final message) => TextSpan(text: message),
                          final shown => TextSpan(
                            text: '$shown',
                            style: TextStyle(
                              color: study.ink,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        },
                      ],
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Remove the ${desk.text(id, 'label')} gauge',
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: () => desk.edit({id: null}),
                ),
              ],
            ),
          ),
        if (measures.isNotEmpty)
          MenuAnchor(
            menuChildren: [
              for (final MapEntry(key: label, value: source)
                  in measures.entries)
                MenuItemButton(
                  onPressed: () => desk.edit({
                    desk.fresh('gauge'): Part('gauge@1', {
                      'label': label,
                      'input': source,
                    }),
                  }),
                  child: Text(label),
                ),
            ],
            builder: (_, menu, _) => Tooltip(
              message: 'Measure something',
              child: TextButton.icon(
                onPressed: () => menu.isOpen ? menu.close() : menu.open(),
                icon: const Icon(Icons.speed_rounded),
                label: const Text('Measure'),
              ),
            ),
          ),
      ],
    );
  }
}

/// A single moving selection for viewpoints and drawing tools. Labels stay
/// still, and wrap inside the control when the learner uses larger type.
class DeskSwitch<T> extends StatelessWidget {
  const DeskSwitch({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final List<({T value, String label, IconData icon})> options;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    final index = options.indexWhere((option) => option.value == selected);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);
    return LayoutBuilder(
      builder: (context, box) {
        final icons =
            box.maxWidth / options.length >=
            MediaQuery.textScalerOf(context).scale(104);
        return DecoratedBox(
          decoration: BoxDecoration(
            color: study.panel,
            border: Border.all(color: study.rim),
            borderRadius: BorderRadius.circular(15),
          ),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Stack(
              children: [
                Positioned.fill(
                  child: AnimatedAlign(
                    duration: duration,
                    curve: Curves.easeOutCubic,
                    alignment: AlignmentDirectional(
                      2 * index / (options.length - 1) - 1,
                      0,
                    ),
                    child: FractionallySizedBox(
                      widthFactor: 1 / options.length,
                      heightFactor: 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: study.action,
                          borderRadius: BorderRadius.circular(11),
                        ),
                      ),
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (final option in options)
                      Expanded(
                        child: Semantics(
                          selected: option.value == selected,
                          inMutuallyExclusiveGroup: true,
                          child: TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(0, 42),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(11),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 8,
                              ),
                              foregroundColor: option.value == selected
                                  ? study.onAction
                                  : study.secondary,
                            ),
                            onPressed: () {
                              if (option.value != selected) {
                                onChanged(option.value);
                              }
                            },
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (icons) ...[
                                  Icon(option.icon, size: 19),
                                  const SizedBox(width: 6),
                                ],
                                Flexible(
                                  child: Text(
                                    option.label,
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Switching tools or reaching the end of playback must not move the
/// drawing or timeline. Reserve the tallest instruction at this text size.
class DeskGuidance<T> extends StatelessWidget {
  const DeskGuidance(this.current, this.options, {super.key});
  final T current;
  final Map<T, String> options;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      for (final entry in options.entries)
        Opacity(
          opacity: entry.key == current ? 1 : 0,
          child: Text(entry.value),
        ),
    ],
  );
}
