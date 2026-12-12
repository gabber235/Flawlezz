import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../motion/ambient.dart';
import 'palette.dart';
import 'stage.dart';

/// The world behind a scene: sky down to the [horizon] (in scene units),
/// ground below it, lit for the time of day. At night the sky has twinkling
/// stars; by day, clouds drift past. A [moon] position puts the moon there at
/// night and the sun there by day. [hills] adds two rolling layers along the
/// horizon, with round trees at [trees] (fractions of the width); [grass]
/// adds tufts along the rim and blades in the foreground for depth.
class Landscape extends StatelessWidget {
  const Landscape({
    super.key,
    required this.horizon,
    this.moon,
    this.hills = false,
    this.trees = const [],
    this.grass = false,
    this.rim = false,
    this.seed = 7,
  });

  final double horizon;
  final Offset? moon;
  final bool hills, grass, rim;
  final List<double> trees;
  final int seed;

  @override
  Widget build(BuildContext context) {
    final view = SceneView.of(context);
    return Positioned.fill(
      child: IgnorePointer(
        child: CustomPaint(
          painter: _LandscapePainter(this, view.palette, view.ambient),
        ),
      ),
    );
  }
}

class _LandscapePainter extends CustomPainter {
  _LandscapePainter(this.l, this.p, this.t);
  final Landscape l;
  final StagePalette p;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, g = l.horizon;
    final rnd = math.Random(l.seed);

    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, Offset(0, g), [
          p.skyTop,
          p.skyBottom,
        ]),
    );

    final moon = l.moon;
    if (p.isNight) {
      for (var i = 0, n = (w * g / 9000).round(); i < n; i++) {
        final x = rnd.nextDouble() * w, y = rnd.nextDouble() * g * .82;
        final r = .7 + rnd.nextDouble() * 1.1;
        final base = .18 + rnd.nextDouble() * .4;
        final a = i % 3 == 0
            ? base * (.35 + .65 * Ambient.twinkle(t, i))
            : base;
        canvas.drawCircle(
          Offset(x, y),
          r,
          Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: a),
        );
      }
      if (moon != null) _moon(canvas, moon, math.min(w, h) * .05);
    } else {
      if (moon != null) _sun(canvas, moon, math.min(w, h) * .055);
      _clouds(canvas, w, g);
    }

    if (l.hills) _hills(canvas, w, g, h);

    canvas.drawRect(
      Rect.fromLTRB(0, g, w, h),
      Paint()
        ..shader = ui.Gradient.linear(Offset(0, g), Offset(0, h), [
          p.groundTop,
          p.groundBottom,
        ]),
    );
    if (l.rim) {
      canvas.drawLine(
        Offset(0, g),
        Offset(w, g),
        Paint()
          ..color = p.rim.withValues(alpha: .7)
          ..strokeWidth = 2,
      );
    }
    if (l.grass) _grass(canvas, w, g, h, rnd);
  }

  void _moon(Canvas c, Offset m, double r) {
    c.drawCircle(
      m,
      r * 4,
      Paint()
        ..shader = ui.Gradient.radial(m, r * 4, [
          p.body.withValues(alpha: .3),
          p.body.withValues(alpha: 0),
        ]),
    );
    c.drawCircle(m, r, Paint()..color = const Color(0xFFF1EFFF));
    final crater = Paint()..color = const Color(0xFFD9D6FF);
    c.drawCircle(m + Offset(r * .35, -r * .2), r * .22, crater);
    c.drawCircle(m + Offset(-r * .3, r * .35), r * .14, crater);
  }

  void _sun(Canvas c, Offset s, double r) {
    c.drawCircle(
      s,
      r * 5,
      Paint()
        ..shader = ui.Gradient.radial(s, r * 5, [
          const Color(0x80FFF3C4),
          const Color(0x00FFF3C4),
        ]),
    );
    c.drawCircle(s, r * 1.5, Paint()..color = const Color(0x55FFFFFF));
    c.drawCircle(s, r, Paint()..color = const Color(0xFFFFF6D8));
  }

  void _clouds(Canvas c, double w, double g) {
    final shapes = [
      (y: g * .16, s: 1.0, start: w * .12, speed: 3.2),
      (y: g * .34, s: .7, start: w * .55, speed: 2.2),
      (y: g * .1, s: .55, start: w * .82, speed: 1.6),
    ];
    for (final cl in shapes) {
      final span = w + 260;
      final x =
          Ambient.drift(t, speed: cl.speed, span: span, start: cl.start) - 130;
      _cloud(c, Offset(x, cl.y), cl.s * 1.15);
    }
  }

  void _cloud(Canvas c, Offset o, double s) {
    final puff = Path()
      ..addOval(
        Rect.fromCircle(center: o + Offset(-34 * s, 6 * s), radius: 20 * s),
      )
      ..addOval(Rect.fromCircle(center: o + Offset(0, -6 * s), radius: 28 * s))
      ..addOval(
        Rect.fromCircle(center: o + Offset(32 * s, 4 * s), radius: 22 * s),
      )
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            o.dx - 54 * s,
            o.dy + 2 * s,
            o.dx + 56 * s,
            o.dy + 24 * s,
          ),
          Radius.circular(12 * s),
        ),
      );
    c.drawPath(
      puff.shift(Offset(0, 5 * s)),
      Paint()
        ..color = const Color(0x1F6C7FB0)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    final b = puff.getBounds();
    c.drawPath(
      puff,
      Paint()
        ..shader = ui.Gradient.linear(b.topCenter, b.bottomCenter, [
          const Color(0xF2FFFFFF),
          const Color(0xD9EAF2FF),
        ]),
    );
  }

  double _hy(double base, double amp, double f, double ph, double x) =>
      base -
      amp * (.6 * math.sin(x * f + ph) + .4 * math.sin(x * f * 2.3 + ph * 1.7));

  Path _hill(double w, double g, double base, double amp, double f, double ph) {
    final path = Path()..moveTo(0, g + 1);
    for (var x = 0.0; x <= w + 16; x += 12) {
      path.lineTo(x, _hy(base, amp, f, ph, x));
    }
    return path
      ..lineTo(w, g + 1)
      ..close();
  }

  void _hills(Canvas c, double w, double g, double h) {
    final fb = g - h * .13, fa = h * .045, nb = g - h * .05, na = h * .026;
    final far = _hill(w, g, fb, fa, .006, 1.2);
    c.drawPath(far, Paint()..color = p.hillFar);
    c.drawPath(
      far,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color =
            (p.isNight ? const Color(0xFF3D3AA8) : const Color(0xFFD6EEDF))
                .withValues(alpha: .6),
    );
    c.drawPath(_hill(w, g, nb, na, .009, 4), Paint()..color = p.hillNear);
    final rnd = math.Random(l.seed + 1);
    for (final fx in l.trees) {
      final x = w * fx, y = _hy(nb, na, .009, 4, x);
      final r = h * (.024 + rnd.nextDouble() * .016);
      final trunk = p.isNight
          ? const Color(0xFF1A1852)
          : const Color(0xFF7A5A3A);
      if (p.dropShadow) {
        c.drawOval(
          Rect.fromCenter(
            center: Offset(x + r * .5, y + 1),
            width: r * 2.2,
            height: r * .4,
          ),
          Paint()..color = p.shade,
        );
      }
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - r * .1, y - r * 1.2, r * .2, r * 1.3),
          Radius.circular(r * .1),
        ),
        Paint()..color = trunk,
      );
      final crown = Offset(x, y - r * 1.6);
      c.drawCircle(crown, r, Paint()..color = p.foliage);
      // Lit from the moon or sun side: a rim of light on the upper right.
      c.drawArc(
        Rect.fromCircle(center: crown, radius: r * .82),
        -math.pi * .55,
        math.pi * .5,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.5, r * .12)
          ..strokeCap = StrokeCap.round
          ..color =
              (p.isNight ? const Color(0xFF5A56D0) : const Color(0xFFB7E3A6))
                  .withValues(alpha: .75),
      );
    }
  }

  void _grass(Canvas c, double w, double g, double h, math.Random rnd) {
    final tuft = Paint()..color = p.grass;
    for (var x = 4.0; x < w; x += 10 + rnd.nextDouble() * 22) {
      final th = 3 + rnd.nextDouble() * 6;
      c.drawPath(
        Path()
          ..moveTo(x, g)
          ..relativeLineTo(th * .35, -th)
          ..relativeLineTo(th * .25, th)
          ..relativeLineTo(th * .3, -th * .7)
          ..relativeLineTo(th * .2, th * .7)
          ..close(),
        tuft,
      );
    }
    final blade = Paint()
      ..color = (p.isNight ? const Color(0xFF0F0D33) : const Color(0xFF6E9A45))
          .withValues(alpha: .8);
    for (var x = 0.0; x < w; x += 6 + rnd.nextDouble() * 14) {
      final bh = 8 + rnd.nextDouble() * 22;
      final sway = Ambient.bob(
        t,
        amplitude: bh * .06,
        period: 5,
        seed: x.toInt(),
      );
      c.drawPath(
        Path()
          ..moveTo(x, h)
          ..quadraticBezierTo(
            x + bh * .1 + sway,
            h - bh * .6,
            x + bh * .35 + sway,
            h - bh,
          )
          ..quadraticBezierTo(x + bh * .3, h - bh * .4, x + bh * .55, h)
          ..close(),
        blade,
      );
    }
  }

  @override
  bool shouldRepaint(_LandscapePainter old) =>
      old.t != t || old.p != p || old.l != l;
}
