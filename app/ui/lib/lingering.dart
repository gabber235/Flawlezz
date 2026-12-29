import 'package:material_ui/material_ui.dart';

/// Moves something in when it is there, and out again when it is gone. On its
/// way out it is only a picture: it takes no taps, focus or drops, and a screen
/// reader does not find it.
class Lingering extends StatefulWidget {
  const Lingering({
    super.key,
    required this.child,
    required this.builder,
    this.arrive = const Duration(milliseconds: 410),
    this.leave = const Duration(milliseconds: 280),
  });
  final Widget? child;
  final Duration arrive, leave;

  /// Places the child, from 0 when it is away to 1 when it is there. It is null
  /// once it has gone.
  final Widget Function(BuildContext context, double amount, Widget? child)
  builder;

  @override
  State<Lingering> createState() => _LingeringState();
}

class _LingeringState extends State<Lingering>
    with SingleTickerProviderStateMixin {
  late final travel =
      AnimationController(vsync: this, value: widget.child == null ? 0 : 1)
        ..addStatusListener((status) {
          if (status == AnimationStatus.dismissed && mounted) {
            setState(() => leaving = null);
          }
        });
  late final amount = CurvedAnimation(
    parent: travel,
    curve: Curves.easeInOutCubic,
    reverseCurve: Curves.easeInOutCubic,
  );
  Widget? leaving;

  /// Something that comes back before it has gone starts afresh.
  int visit = 0;

  @override
  void didUpdateWidget(Lingering old) {
    super.didUpdateWidget(old);
    final (was, now) = (old.child != null, widget.child != null);
    if (was == now) return;
    final still = MediaQuery.disableAnimationsOf(context);
    if (now) visit++;
    leaving = now || still ? null : old.child;
    if (still) {
      travel.value = now ? 1 : 0;
    } else {
      travel
        ..duration = widget.arrive
        ..reverseDuration = widget.leave;
      now ? travel.forward() : travel.reverse();
    }
  }

  @override
  void dispose() {
    amount.dispose();
    travel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.child ?? leaving;
    final gone = widget.child == null;
    final shown = child == null
        ? null
        : KeyedSubtree(
            key: ValueKey(visit),
            child: ExcludeFocus(
              excluding: gone,
              child: IgnorePointer(
                ignoring: gone,
                child: ExcludeSemantics(excluding: gone, child: child),
              ),
            ),
          );
    return AnimatedBuilder(
      animation: amount,
      builder: (context, _) => widget.builder(context, amount.value, shown),
    );
  }
}
