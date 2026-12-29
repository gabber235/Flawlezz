import 'package:material_ui/material_ui.dart';

Duration formSlideTime(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : const Duration(milliseconds: 340);

/// Keep only the incoming form in the layout, focus order and semantics tree.
/// A departing form must never accept a keystroke meant for its replacement.
Widget formOverlay(Widget? current, List<Widget> previous) => Stack(
  alignment: Alignment.topLeft,
  children: [
    for (final child in previous)
      Positioned(
        top: 0,
        left: 0,
        right: 0,
        child: ExcludeSemantics(
          child: ExcludeFocus(child: IgnorePointer(child: child)),
        ),
      ),
    ?current,
  ],
);

class FormSlide extends StatelessWidget {
  const FormSlide({required this.second, required this.child, super.key});
  final bool second;
  final Widget child;

  static Widget _slide(Widget child, Animation<double> animation) {
    final side = child.key == const ValueKey(true) ? 1.0 : -1.0;
    return FadeTransition(
      opacity: Tween<double>(begin: .3, end: 1).animate(animation),
      child: SlideTransition(
        position: Tween(
          begin: Offset(1.05 * side, 0),
          end: Offset.zero,
        ).animate(animation),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final duration = formSlideTime(context);
    if (duration == Duration.zero) return child;
    return ClipRect(
      child: AnimatedSize(
        alignment: Alignment.topCenter,
        duration: duration,
        curve: Curves.easeInOutCubic,
        child: AnimatedSwitcher(
          duration: duration,
          switchInCurve: Curves.easeInOut,
          switchOutCurve: Curves.easeInOut,
          transitionBuilder: _slide,
          layoutBuilder: formOverlay,
          child: KeyedSubtree(key: ValueKey(second), child: child),
        ),
      ),
    );
  }
}
