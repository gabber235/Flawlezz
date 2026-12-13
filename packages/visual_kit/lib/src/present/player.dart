import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../stage/palette.dart';
import '../stage/stage.dart';
import '../steps/controller.dart';
import '../steps/events.dart';
import '../steps/step_bar.dart';
import 'turn_sideways.dart';

/// Drives a [SceneController] from the display's frames and keeps its
/// reduced motion setting in step with the platform. Starts the visual when
/// it first shows.
class SceneClock extends StatefulWidget {
  const SceneClock({super.key, required this.controller, required this.child});
  final SceneController controller;
  final Widget child;

  @override
  State<SceneClock> createState() => _SceneClockState();
}

class _SceneClockState extends State<SceneClock>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    widget.controller.start();
    _ticker.start();
  }

  void _tick(Duration now) {
    final dt = (now - _last).inMicroseconds / 1e6;
    _last = now;
    // A long gap (a stalled frame, a debugger) must not skip a part.
    widget.controller.advance(dt.clamp(0, .1));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    widget.controller.reducedMotion = MediaQuery.of(context).disableAnimations;
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Whether [size] is a phone held upright, where big scenes ask to be turned.
bool isUprightPhone(Size size) => size.width < 640 && size.height > size.width;

/// A visual at full size: the stage, the step bar docked at its bottom, the
/// keyboard (Space plays or pauses, Left and Right step, Escape closes), and
/// the turn sideways prompt on a phone held upright.
class VisualPlayer extends StatefulWidget {
  const VisualPlayer({
    super.key,
    required this.controller,
    required this.scene,
    this.onClose,
    this.palette,
  });

  final SceneController controller;
  final SceneBuilder scene;

  /// Shows a back button and takes Escape when set.
  final VoidCallback? onClose;
  final StagePalette? palette;

  /// A route that shows [scene] full screen with a fresh controller for
  /// [controller]'s spec, reporting the opening and closing on it.
  static Route<void> route({
    required SceneController controller,
    required SceneBuilder scene,
  }) => PageRouteBuilder<void>(
    opaque: false,
    barrierColor: const Color(0x8A000000),
    transitionDuration: const Duration(milliseconds: 340),
    reverseTransitionDuration: const Duration(milliseconds: 240),
    pageBuilder: (context, _, _) =>
        _FullScreen(controller: controller, scene: scene),
    transitionsBuilder: (context, a, _, child) {
      final curved = CurvedAnimation(
        parent: a,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween(begin: .94, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );

  @override
  State<VisualPlayer> createState() => _VisualPlayerState();
}

class _VisualPlayerState extends State<VisualPlayer> {
  final _focus = FocusNode(debugLabel: 'visual player');

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  KeyEventResult _key(FocusNode node, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final c = widget.controller;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.space && e is KeyDownEvent) {
      c.playPause();
    } else if (k == LogicalKeyboardKey.arrowRight) {
      c.next();
    } else if (k == LogicalKeyboardKey.arrowLeft) {
      c.previous();
    } else if (k == LogicalKeyboardKey.escape && widget.onClose != null) {
      widget.onClose!();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final p = widget.palette ?? StagePalette.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        final upright = c.spec.big && isUprightPhone(size);
        if (c.blocked != upright) {
          SchedulerBinding.instance.addPostFrameCallback(
            (_) => c.blocked = upright,
          );
        }
        if (upright) return TurnSidewaysPrompt(palette: p);

        final dense = size.height < 500 || size.width < 700;
        final barGap = dense ? 8.0 : 14.0;
        final reserve = c.spec.stepped
            ? StepBar.heightFor(dense: dense) + barGap + 10
            : 0.0;
        return SceneClock(
          controller: c,
          child: Focus(
            focusNode: _focus,
            autofocus: true,
            onKeyEvent: _key,
            child: GestureDetector(
              // A tap on empty stage gives the keyboard back to the player.
              onTap: _focus.requestFocus,
              behavior: HitTestBehavior.translucent,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Stage(
                      controller: c,
                      scene: widget.scene,
                      reserveBottom: reserve,
                      radius: dense ? 22 : 28,
                      palette: p,
                    ),
                  ),
                  if (c.spec.stepped)
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: barGap,
                      child: Center(
                        child: StepBar(controller: c, dense: dense, palette: p),
                      ),
                    ),
                  if (widget.onClose != null)
                    Positioned(
                      top: 12,
                      left: 12,
                      child: _BackButton(onTap: widget.onClose!, palette: p),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _FullScreen extends StatefulWidget {
  const _FullScreen({required this.controller, required this.scene});
  final SceneController controller;
  final SceneBuilder scene;

  @override
  State<_FullScreen> createState() => _FullScreenState();
}

class _FullScreenState extends State<_FullScreen> {
  late final SceneController _full = SceneController(widget.controller.spec);
  late final StreamSubscription<VisualEvent> _forward;

  @override
  void initState() {
    super.initState();
    _forward = _full.events.listen(widget.controller.relay);
    widget.controller.reportView(fullScreen: true);
  }

  @override
  void dispose() {
    widget.controller.reportView(fullScreen: false);
    _forward.cancel();
    _full.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final phone = MediaQuery.sizeOf(context).shortestSide < 600;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.all(phone ? 12 : 24),
        child: VisualPlayer(
          controller: _full,
          scene: widget.scene,
          onClose: () => Navigator.of(context).pop(),
        ),
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onTap, required this.palette});
  final VoidCallback onTap;
  final StagePalette palette;

  @override
  Widget build(BuildContext context) {
    final night = palette.isNight;
    final ink = night ? const Color(0xFFFFFFFF) : palette.ink;
    return Semantics(
      button: true,
      label: 'Back to the chat',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: ClipOval(
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: Container(
                width: 44,
                height: 44,
                color: night
                    ? const Color(0x8C141240)
                    : const Color(0xA6FFFFFF),
                child: CustomPaint(painter: _ClosePainter(ink)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ClosePainter extends CustomPainter {
  _ClosePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final p = Paint()
      ..color = color
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(c + const Offset(-6, -6), c + const Offset(6, 6), p)
      ..drawLine(c + const Offset(6, -6), c + const Offset(-6, 6), p);
  }

  @override
  bool shouldRepaint(_ClosePainter old) => old.color != color;
}
