import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../motion/ambient.dart';
import 'palette.dart';
import 'stage.dart';

/// A calm backdrop for diagrams and charts: the stage's sky with a soft pool
/// of light on the floor, faint twinkling stars at night and a warm glow by
/// day. Nothing drifts across the middle, so it never competes with the
/// content in front of it.
class Studio extends StatelessWidget {
  const Studio({super.key, this.seed = 3});
  final int seed;

  @override
  Widget build(BuildContext context) {
    final view = SceneView.of(context);
    return Positioned.fill(
      child: IgnorePointer(
        child: CustomPaint(
          painter: _StudioPainter(view.palette, view.ambient, seed),
        ),
      ),
    );
  }
}

class _StudioPainter extends CustomPainter {
  _StudioPainter(this.p, this.t, this.seed);
  final StagePalette p;
  final double t;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, Offset(0, h), [
          p.skyTop,
          p.skyBottom,
        ]),
    );
    // The light the scene stands in.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.radial(Offset(w * .78, -h * .1), w * .7, [
          (p.isNight ? const Color(0xFF6A66FF) : const Color(0xFFFFF6E0))
              .withValues(alpha: p.isNight ? .16 : .55),
          const Color(0x00FFFFFF),
        ]),
    );
    // A pool of light on the floor gives the stage depth.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w / 2, h * 1.02),
        width: w * 1.3,
        height: h * .55,
      ),
      Paint()
        ..shader = ui.Gradient.radial(Offset(w / 2, h * 1.02), w * .65, [
          (p.isNight ? p.rim : const Color(0xFFFFE2B8)).withValues(
            alpha: p.isNight ? .22 : .55,
          ),
          const Color(0x00FFFFFF),
        ]),
    );
    final rnd = math.Random(seed);
    if (p.isNight) {
      for (var i = 0; i < 70; i++) {
        final x = rnd.nextDouble() * w, y = rnd.nextDouble() * h * .9;
        final r = .6 + rnd.nextDouble() * 1.1;
        final a = .25 + .45 * Ambient.twinkle(t, i);
        canvas.drawCircle(
          Offset(x, y),
          r,
          Paint()..color = Color.fromRGBO(255, 255, 255, a * .7),
        );
      }
    } else {
      // Soft motes of light, very faint, drifting slowly.
      for (var i = 0; i < 9; i++) {
        final x =
            (rnd.nextDouble() * w + t * (4 + rnd.nextDouble() * 4)) %
                (w + 200) -
            100;
        final y = rnd.nextDouble() * h * .8;
        final r = 40 + rnd.nextDouble() * 90;
        canvas.drawCircle(
          Offset(x, y),
          r,
          Paint()
            ..shader = ui.Gradient.radial(Offset(x, y), r, [
              const Color(0x30FFFFFF),
              const Color(0x00FFFFFF),
            ]),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_StudioPainter old) => old.t != t || old.p != p;
}
