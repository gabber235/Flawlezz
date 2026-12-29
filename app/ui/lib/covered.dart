import 'package:material_ui/material_ui.dart';

/// A page with, for a while, another page over it. [under] stays mounted at
/// the same line, with any open details and unsent text. Only the visible page
/// animates or takes focus.
class Covered extends StatelessWidget {
  const Covered({super.key, required this.under, this.over});
  final Widget under;
  final Widget? over;

  /// Whether another page lies over the one at [context]. Both share one route,
  /// so the system's back reaches both, and only the upper one may answer.
  static bool hides(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_Under>()?.covered ?? false;

  @override
  Widget build(BuildContext context) {
    final over = this.over;
    final covered = over != null;
    final hidden =
        covered ||
        (context.dependOnInheritedWidgetOfExactType<_Under>()?.covered ??
            false);
    final still = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: covered ? 1 : 0),
      duration: still ? Duration.zero : const Duration(milliseconds: 410),
      curve: Curves.easeInOutCubic,
      child: ExcludeFocus(
        excluding: covered,
        child: IgnorePointer(
          ignoring: covered,
          child: ExcludeSemantics(
            excluding: covered,
            child: _Under(covered: hidden, child: under),
          ),
        ),
      ),
      builder: (context, amount, under) => Stack(
        fit: StackFit.expand,
        children: [
          Offstage(
            offstage: covered && amount == 1,
            // A menu lives in an overlay. Let its close animation complete
            // before suspending the hidden page.
            child: TickerMode(
              enabled: !covered || amount < 1,
              child: Transform.scale(
                scale: still ? 1 : 1 + .023 * amount,
                alignment: Alignment.topRight,
                child: under,
              ),
            ),
          ),
          if (over != null)
            Opacity(
              opacity: amount,
              child: Transform.scale(
                scale: still ? 1 : 1 + .032 * (1 - amount),
                alignment: Alignment.topRight,
                child: over,
              ),
            ),
        ],
      ),
    );
  }
}

class _Under extends InheritedWidget {
  const _Under({required this.covered, required super.child});
  final bool covered;

  @override
  bool updateShouldNotify(_Under old) => covered != old.covered;
}
