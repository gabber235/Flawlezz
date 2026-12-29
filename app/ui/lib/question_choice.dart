import 'package:material_ui/material_ui.dart';

import 'equations.dart';
import 'question_answer.dart';
import 'question_ink.dart';
import 'study.dart';

/// Options on slips of paper. The learner circles one.
class QuestionChoice extends StatefulWidget {
  const QuestionChoice({
    super.key,
    required this.options,
    required this.draft,
    required this.enabled,
  });
  final List<String> options;
  final TextEditingController draft;
  final bool enabled;

  @override
  State<QuestionChoice> createState() => _QuestionChoiceState();
}

class _QuestionChoiceState extends State<QuestionChoice> {
  late final slot = AnswerSlot(widget.draft, (line) => _option(line) != null);

  /// The option that [line] names. A typed answer may differ in capitals,
  /// unless that leaves more than one.
  String? _option(String line) {
    if (widget.options.contains(line)) return line;
    final near = widget.options.where(
      (option) => option.toLowerCase() == line.toLowerCase(),
    );
    return near.length == 1 ? near.first : null;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final paired =
          box.maxWidth >= 460 &&
          MediaQuery.textScalerOf(context).scale(18) <= 22 &&
          widget.options.every((o) => o.length <= 16 && !o.contains(r'$'));
      return ListenableBuilder(
        listenable: widget.draft,
        builder: (context, _) {
          final answer = slot.answer;
          final chosen = answer == null ? null : _option(answer.trim());
          final slips = [
            for (final option in widget.options)
              _Slip(
                option,
                chosen: option == chosen,
                choose: widget.enabled ? () => slot.put(option) : null,
              ),
          ];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              if (paired)
                for (var i = 0; i < slips.length; i += 2)
                  Row(
                    spacing: 12,
                    children: [
                      Expanded(child: slips[i]),
                      Expanded(
                        child: i + 1 < slips.length
                            ? slips[i + 1]
                            : const SizedBox.shrink(),
                      ),
                    ],
                  )
              else
                ...slips,
            ],
          );
        },
      );
    },
  );
}

class _Slip extends StatelessWidget {
  const _Slip(this.option, {required this.chosen, required this.choose});
  final String option;
  final bool chosen;
  final VoidCallback? choose;

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    final style = DefaultTextStyle.of(context).style.copyWith(
      fontSize: readsLarge(context) ? 20 : 18,
      height: 1.35,
      color: chosen
          ? study.accent
          : choose == null
          ? study.muted
          : study.ink,
    );
    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: chosen,
        child: TextButton(
          onPressed: choose,
          clipBehavior: Clip.none,
          style: ButtonStyle(
            alignment: AlignmentDirectional.centerStart,
            backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
            overlayColor: const WidgetStatePropertyAll(Colors.transparent),
            minimumSize: const WidgetStatePropertyAll(Size(48, 60)),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: VisualDensity.standard,
            padding: const WidgetStatePropertyAll(
              EdgeInsets.fromLTRB(26, 17, 26, 19),
            ),
            backgroundBuilder: (context, states, child) => PaperSlip(
              chosen: chosen,
              pressed: states.contains(WidgetState.pressed),
              hovered: states.contains(WidgetState.hovered),
              focused: states.contains(WidgetState.focused),
              child: child,
            ),
          ),
          child: PenLoop(
            closed: chosen,
            child: Text.rich(
              tutorSpan(option, style),
              textWidthBasis: TextWidthBasis.longestLine,
            ),
          ),
        ),
      ),
    );
  }
}
