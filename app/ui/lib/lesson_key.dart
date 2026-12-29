import 'package:material_ui/material_ui.dart';

import 'home_palette.dart';
import 'study.dart';

enum KeyTone {
  /// The one action that moves the lesson on.
  accent,

  /// Everything else.
  quiet,
}

/// A button that stands on a solid edge and goes down when pressed. Without
/// a [label] it is square, and [tooltip] names it.
class LessonKey extends StatelessWidget {
  const LessonKey({
    super.key,
    required this.onPressed,
    this.icon,
    this.label,
    this.tooltip,
    this.tone = KeyTone.quiet,
  }) : assert(label != null || (icon != null && tooltip != null));

  final VoidCallback? onPressed;
  final IconData? icon;
  final String? label, tooltip;
  final KeyTone tone;

  static const _rise = 2.0;

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    final (face, mark, edge) = onPressed == null
        ? (
            Color.lerp(study.panel, study.lavender, .12)!,
            study.secondary.withValues(alpha: .62),
            study.rim,
          )
        : switch (tone) {
            KeyTone.accent => (
              study.action,
              study.onAction,
              Color.lerp(study.action, Colors.black, .42)!,
            ),
            KeyTone.quiet => (
              Color.lerp(study.panel, study.lavender, study.dark ? .09 : .025)!,
              study.ink,
              Color.lerp(study.panel, study.lavender, study.dark ? .32 : .38)!,
            ),
          };
    final still = MediaQuery.disableAnimationsOf(context);
    final glyph = icon == null ? null : Icon(icon, size: 22);
    final button = FilledButton(
      onPressed: onPressed,
      clipBehavior: Clip.none,
      style: ButtonStyle(
        elevation: const WidgetStatePropertyAll(0),
        backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        foregroundColor: WidgetStatePropertyAll(mark),
        minimumSize: const WidgetStatePropertyAll(Size(48, 48 + _rise)),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.standard,
        padding: WidgetStatePropertyAll(
          label == null
              ? const EdgeInsets.all(12)
              : EdgeInsets.fromLTRB(icon == null ? 16 : 14, 10, 16, 10),
        ),
        backgroundBuilder: (context, states, child) {
          final down = states.contains(WidgetState.pressed);
          return AnimatedContainer(
            duration: still
                ? Duration.zero
                : Duration(milliseconds: down ? 40 : 140),
            curve: Curves.easeOut,
            margin: EdgeInsets.only(
              top: down ? _rise - 1 : 0,
              bottom: down ? 1 : _rise,
            ),
            decoration: BoxDecoration(
              color: states.contains(WidgetState.hovered) && !down
                  ? Color.lerp(face, mark, .08)
                  : face,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                color: states.contains(WidgetState.focused) ? study.gold : edge,
                width: states.contains(WidgetState.focused) ? 3 : 1.4,
              ),
              boxShadow: [
                BoxShadow(color: edge, offset: Offset(0, down ? 1 : _rise)),
              ],
            ),
            child: child,
          );
        },
      ),
      child: label == null
          ? glyph
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (glyph != null) ...[glyph, const SizedBox(width: 8)],
                Flexible(child: Text(label!)),
              ],
            ),
    );
    return tooltip == null
        ? button
        : MergeSemantics(
            child: Tooltip(message: tooltip, child: button),
          );
  }
}
