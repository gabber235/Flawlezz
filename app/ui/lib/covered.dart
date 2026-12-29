import 'package:material_ui/material_ui.dart';

/// A page with, for a while, another page over it. [under] stays mounted at
/// the same line, with any open details and unsent text. Only the visible page
/// animates or takes focus.
class Covered extends StatelessWidget {
  const Covered({super.key, required this.under, this.over});
  final Widget under;
  final Widget? over;

  @override
  Widget build(BuildContext context) {
    final over = this.over;
    final covered = over != null;
    final still = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: covered ? 1 : 0),
      duration: still ? Duration.zero : const Duration(milliseconds: 410),
      curve: Curves.easeInOutCubic,
      child: ExcludeFocus(
        excluding: covered,
        child: IgnorePointer(
          ignoring: covered,
          child: ExcludeSemantics(excluding: covered, child: under),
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
