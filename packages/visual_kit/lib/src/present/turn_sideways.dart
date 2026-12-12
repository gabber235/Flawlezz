import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../stage/palette.dart';

/// Shown instead of a big scene on a phone held upright: a phone that turns
/// on its side, and one plain sentence. The scene's time stands still
/// meanwhile (the player blocks its controller).
class TurnSidewaysPrompt extends StatefulWidget {
  const TurnSidewaysPrompt({
    super.key,
    this.message = 'Turn your phone sideways to see the whole scene',
    this.palette,
  });

  final String message;
  final StagePalette? palette;

  @override
  State<TurnSidewaysPrompt> createState() => _TurnSidewaysPromptState();
}

class _TurnSidewaysPromptState extends State<TurnSidewaysPrompt>
    with SingleTickerProviderStateMixin {
  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4500),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _turn.stop();
    } else if (!_turn.isAnimating) {
      _turn.repeat();
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  /// The turn: upright, a quarter turn to the left, hold, back.
  static double _angle(double t) {
    const ease = Cubic(.6, 0, .3, 1);
    if (t < .25) return 0;
    if (t < .45) return -math.pi / 2 * ease.transform((t - .25) / .2);
    if (t < .85) return -math.pi / 2;
    return -math.pi / 2 * (1 - ease.transform((t - .85) / .15));
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette ?? StagePalette.of(context);
    return Semantics(
      container: true,
      label: widget.message,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [p.skyTop, p.skyBottom],
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0, -.16),
              radius: .9,
              colors: [
                p.gold.withValues(alpha: p.isNight ? .16 : .22),
                p.gold.withValues(alpha: 0),
              ],
              stops: const [0, .5],
            ),
          ),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox.square(
                    dimension: 112,
                    child: AnimatedBuilder(
                      animation: _turn,
                      builder: (context, _) => CustomPaint(
                        painter: _PhonePainter(_angle(_turn.value), p),
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 300),
                    child: Text(
                      widget.message,
                      textAlign: TextAlign.center,
                      style: StageType.caption.copyWith(
                        fontSize: 21,
                        color: p.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PhonePainter extends CustomPainter {
  _PhonePainter(this.angle, this.p);
  final double angle;
  final StagePalette p;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 120;
    canvas.scale(s);
    // The dotted arc the phone turns along.
    final arc = Path()
      ..addArc(
        Rect.fromCircle(center: const Offset(60, 66), radius: 40),
        math.pi * .97,
        math.pi * .62,
      );
    final dash = Paint()
      ..color = p.lilac.withValues(alpha: .7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (final m in arc.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 9) {
        final t = m.getTangentForOffset(d)!.position;
        canvas.drawPoints(ui.PointMode.points, [t], dash);
      }
    }
    canvas
      ..translate(60, 60)
      ..rotate(angle)
      ..translate(-60, -60);
    canvas.drawRRect(
      RRect.fromLTRBR(40, 18, 80, 102, const Radius.circular(10)),
      Paint()..color = p.body,
    );
    canvas.drawRRect(
      RRect.fromLTRBR(45, 27, 75, 91, const Radius.circular(5)),
      Paint()..color = p.screen,
    );
    final gold = Paint()..color = p.gold;
    canvas
      ..drawRRect(
        RRect.fromLTRBR(50, 56, 58, 61, const Radius.circular(2.5)),
        gold,
      )
      ..drawRRect(
        RRect.fromLTRBR(61, 50, 69, 55, const Radius.circular(2.5)),
        gold,
      )
      ..drawRRect(
        RRect.fromLTRBR(54, 95, 66, 98, const Radius.circular(1.5)),
        Paint()..color = p.bodyShade,
      );
  }

  @override
  bool shouldRepaint(_PhonePainter old) => old.angle != angle || old.p != p;
}
