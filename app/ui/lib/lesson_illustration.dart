import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// A paper book in the same cut-paper style as the tutor. The page folds
/// open once, in time with the proposal's arrival.
class LessonIllustration extends StatefulWidget {
  const LessonIllustration({required this.dark, super.key});
  final bool dark;

  @override
  State<LessonIllustration> createState() => _LessonIllustrationState();
}

class _LessonIllustrationState extends State<LessonIllustration>
    with SingleTickerProviderStateMixin {
  late final drift = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 7200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      drift.reset();
    } else if (!drift.isAnimating) {
      drift.repeat();
    }
  }

  @override
  void dispose() {
    drift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: still ? 1 : 0, end: 1),
          duration: still ? Duration.zero : const Duration(milliseconds: 960),
          curve: const Interval(.22, 1, curve: Curves.easeOutCubic),
          builder: (_, t, _) =>
              CustomPaint(painter: _Book(widget.dark, still ? 1 : t, drift)),
        ),
      ),
    );
  }
}

class _Book extends CustomPainter {
  _Book(this.dark, this.t, this.drift) : super(repaint: drift);
  final Animation<double> drift;
  final bool dark;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 200);
    final phase = drift.value * 2 * math.pi;
    final lift = t * math.sin(phase);
    final glow = dark ? const Color(0xffffdea5) : const Color(0xff9f7ac3);
    final light = dark ? const Color(0xffe6dcff) : const Color(0xff725194);
    final halo = Rect.fromCircle(center: const Offset(99, 87), radius: 96);
    canvas.drawOval(
      halo,
      Paint()
        ..shader = RadialGradient(
          colors: [glow.withValues(alpha: .21), glow.withValues(alpha: 0)],
        ).createShader(halo),
    );
    void star(double x, double y, double r, Color color) {
      r *= 1 + .16 * t * math.sin(phase * 2 + x);
      final path = Path()
        ..moveTo(x, y - r)
        ..quadraticBezierTo(x + r * .08, y - r * .12, x + r * .78, y)
        ..quadraticBezierTo(x + r * .08, y + r * .12, x, y + r)
        ..quadraticBezierTo(x - r * .08, y + r * .12, x - r * .78, y)
        ..quadraticBezierTo(x - r * .08, y - r * .12, x, y - r);
      canvas.drawPath(path, Paint()..color = color);
    }

    final arc = Path()
      ..moveTo(19, 98)
      ..cubicTo(53, 5, 158, 12, 181, 77);
    final pen = Paint()
      ..color = light.withValues(alpha: .44)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    final orbit = arc.computeMetrics().first;
    for (double d = 0; d < orbit.length * t; d += 6) {
      canvas.drawPath(orbit.extractPath(d, d + 3), pen);
    }
    star(43, 53, 6, light);
    star(157, 43, 9 * t, glow);
    star(171, 116, 5, light);
    star(27, 127, 3, glow);
    star(92, 43, 13 * t, glow);
    star(110, 55, 5 * t, light);
    canvas.translate(100, 128 + 7 * (1 - t) - 4.5 * lift);
    canvas.rotate(-.14 + .025 * math.sin(phase + .5) * t);
    for (final side in [-1, 1]) {
      canvas.save();
      canvas.scale(side * (.64 + .36 * t), 1);
      void page(int color, double dy, double rise, double width) {
        canvas.drawPath(
          Path()
            ..moveTo(0, dy)
            ..quadraticBezierTo(26, dy - rise, width, dy - 9)
            ..lineTo(width - 5, dy - 58)
            ..quadraticBezierTo(21, dy - 66 - rise * .28, 0, dy - 49)
            ..close(),
          Paint()..color = Color(color),
        );
      }

      page(0xff281e50, 8, 13, 64);
      page(side < 0 ? 0xff8774c4 : 0xffa493de, 5, 13, 64);
      page(side < 0 ? 0xffc7b1da : 0xffe3c9d7, 1, 16, 60);
      page(side < 0 ? 0xffffe2bc : 0xfffff3d9, -3, 21 + side * 1.8 * lift, 57);
      if (side == 1) {
        canvas.drawPath(
          Path()
            ..moveTo(0, -3)
            ..lineTo(0, -52)
            ..lineTo(13, -61)
            ..close(),
          Paint()..color = const Color(0xfff6d2ac),
        );
        final ribbon = 2.4 * math.sin(phase - .68) * t;
        canvas.drawPath(
          Path()
            ..moveTo(26, -15)
            ..lineTo(27 + ribbon, 11)
            ..lineTo(32 + ribbon, 6)
            ..lineTo(38 + ribbon, 10)
            ..lineTo(36, -15)
            ..close(),
          Paint()..color = const Color(0xffeb8061),
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Book old) =>
      t != old.t || dark != old.dark || drift != old.drift;
}
