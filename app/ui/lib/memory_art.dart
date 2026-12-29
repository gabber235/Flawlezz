import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'home_palette.dart';
import 'study.dart';

/// The notebook the tutor keeps. Every note is a star above it, so the sky
/// fills as the tutor learns more and loses a star when a note is deleted.
class MemoryConstellation extends StatefulWidget {
  const MemoryConstellation({
    super.key,
    required this.notes,
    required this.width,
  });
  final int notes;
  final double width;

  @override
  State<MemoryConstellation> createState() => _MemoryConstellationState();
}

class _MemoryConstellationState extends State<MemoryConstellation> {
  bool near = false;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final dark = Study.of(context).dark;
    final lit = math.min(widget.notes, _ConstellationPainter.stars.length);
    Widget draw(double opened, double lit, double glow) => CustomPaint(
      size: Size(widget.width, widget.width * 200 / 280),
      painter: _ConstellationPainter(dark, opened, lit, glow),
    );
    if (still) return ExcludeSemantics(child: draw(1, lit.toDouble(), 0));
    return ExcludeSemantics(
      child: MouseRegion(
        onEnter: (_) => setState(() => near = true),
        onExit: (_) => setState(() => near = false),
        child: RepaintBoundary(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 1500),
            builder: (_, opened, _) => TweenAnimationBuilder<double>(
              tween: Tween(end: lit.toDouble()),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeInOutCubic,
              builder: (_, lit, _) => TweenAnimationBuilder<double>(
                tween: Tween(end: near ? 1 : 0),
                duration: const Duration(milliseconds: 420),
                curve: Curves.easeInOutCubic,
                builder: (_, glow, _) => draw(opened, lit, glow),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ConstellationPainter extends CustomPainter {
  const _ConstellationPainter(this.dark, this.opened, this.lit, this.glow);
  final bool dark;
  final double opened, lit, glow;

  /// In the order they light up, on the 280 by 200 artboard.
  static const stars = [
    Offset(142, 84),
    Offset(104, 62),
    Offset(182, 58),
    Offset(66, 84),
    Offset(218, 82),
    Offset(134, 30),
    Offset(78, 28),
    Offset(208, 24),
    Offset(34, 50),
    Offset(250, 48),
  ];
  static const links = [
    (0, 1),
    (0, 2),
    (1, 3),
    (2, 4),
    (1, 5),
    (1, 6),
    (2, 7),
    (3, 8),
    (4, 9),
  ];

  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 280);
    final s = Study(dark);
    final open = Curves.easeOutCubic.transform((opened / .45).clamp(0, 1));

    double shown(int star) {
      final start = .25 + star * .05;
      return Curves.easeOutCubic.transform(
            ((opened - start) / .3).clamp(0, 1),
          ) *
          (lit - star).clamp(0, 1);
    }

    // Stars leave the gutter of the notebook for their place in the sky.
    Offset at(int star) =>
        Offset.lerp(const Offset(140, 142), stars[star], shown(star))!;

    for (final (from, to) in links) {
      final strength = math.min(shown(from), shown(to));
      if (strength == 0) continue;
      c.drawLine(
        at(from),
        at(to),
        Paint()
          ..color = s.lavender.withValues(alpha: (.42 + .3 * glow) * strength)
          ..strokeWidth = 1.5,
      );
    }
    for (var i = 0; i < stars.length; i++) {
      final strength = shown(i);
      if (strength < 1) {
        c.drawCircle(
          stars[i],
          2.2,
          Paint()
            ..color = s.lavender.withValues(alpha: .5 * open * (1 - strength)),
        );
      }
      if (strength > 0) {
        final radius = (i == 0 ? 11.0 : 7.0 + i % 3) * strength + 2 * glow;
        paintStar(c, at(i), radius, s, i.isEven);
      }
    }

    // The two halves open from the spine.
    for (final side in [-1.0, 1.0]) {
      c
        ..save()
        ..translate(140, 0)
        ..scale(side * (.25 + .75 * open), 1);
      Path page(double inset, double lift) => Path()
        ..moveTo(0, 142 - lift)
        ..cubicTo(
          24,
          126 - lift,
          58,
          126 - lift,
          94 - inset,
          136 - lift - 3 * glow,
        )
        ..lineTo(94 - inset, 182 - lift - 3 * glow)
        ..cubicTo(58, 172 - lift, 24, 172 - lift, 0, 188 - lift)
        ..close();
      c
        ..drawPath(page(-6, -5), Paint()..color = const Color(0xff7f6bca))
        ..drawPath(page(0, 0), Paint()..color = const Color(0xffd6caff))
        ..drawPath(
          page(3, 5),
          Paint()..color = Color(dark ? 0xfffff3dc : 0xfffffdfa),
        )
        ..drawPath(
          page(3, 5),
          Paint()
            ..color = const Color(0xffa795d8)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..strokeJoin = StrokeJoin.round,
        );
      final line = Paint()
        ..color = const Color(0xffa795d8)
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round;
      for (var row = 0; row < 3; row++) {
        // A notebook without notes is still blank.
        final drawn =
            ((opened - .35 - row * .1) / .25).clamp(0.0, 1.0) *
            lit.clamp(0.0, 1.0);
        if (drawn == 0) continue;
        final y = 139.0 + row * 10;
        c.drawLine(
          Offset(20, y),
          Offset(20 + (row == 2 ? 30 : 52) * drawn, y - 1.5 * drawn),
          line,
        );
      }
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_ConstellationPainter old) =>
      old.dark != dark ||
      old.opened != opened ||
      old.lit != lit ||
      old.glow != glow;
}

void paintStar(Canvas c, Offset at, double r, Study s, bool warm) {
  final Offset(dx: x, dy: y) = at;
  c.drawPath(
    Path()
      ..moveTo(x, y - r)
      ..quadraticBezierTo(x, y, x + r * .85, y)
      ..quadraticBezierTo(x, y, x, y + r)
      ..quadraticBezierTo(x, y, x - r * .85, y)
      ..quadraticBezierTo(x, y, x, y - r),
    Paint()
      ..color = warm
          ? (s.dark ? const Color(0xffffda8e) : const Color(0xffbc712d))
          : s.lavender,
  );
}
