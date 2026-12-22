import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'study.dart';

/// The folded bird also appears on the horizon and on the launcher.
class FoldedBird extends StatelessWidget {
  const FoldedBird({super.key, this.size = 38});
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _Bird());
}

class _Bird extends CustomPainter {
  const _Bird();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100);
    void fold(int color, List<Offset> corners) {
      canvas.drawPath(
        Path()..addPolygon(corners, true),
        Paint()..color = Color(color),
      );
    }

    const tip = Offset(89, 29), breast = Offset(65, 72), tail = Offset(2, 61);
    const joint = Offset(48, 57), back = Offset(61, 43), wing = Offset(18, 8);
    fold(0xff168075, [back, Offset(53, 12), Offset(42, 33), joint]);
    fold(0xfff5803b, [tail, joint, breast, Offset(22, 72)]);
    fold(0xffc44836, [joint, breast, Offset(18, 87)]);
    fold(0xffffb331, [wing, back, breast, joint]);
    fold(0xffffdc6a, [wing, back, joint]);
    fold(0xfff68230, [back, Offset(77, 21), tip, breast]);
    fold(0xffffcb45, [Offset(77, 21), tip, back]);
    fold(0xffd54a31, [tip, Offset(99, 38), Offset(86, 36)]);
    canvas.drawCircle(
      const Offset(79, 30),
      2.4,
      Paint()..color = const Color(0xff35213b),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Bird oldDelegate) => false;
}

class Wordmark extends StatelessWidget {
  const Wordmark({super.key});
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const FoldedBird(),
      const SizedBox(width: 6),
      Text('Flawlezz', style: Study.of(context).title(25)),
    ],
  );
}

/// A cut-paper landscape. All positions share a single 400 × 225 artboard.
class Observatory extends StatelessWidget {
  const Observatory({super.key});

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: AspectRatio(
      aspectRatio: 400 / 225,
      child: CustomPaint(painter: _Hills(Study.of(context).dark)),
    ),
  );
}

class _Hills extends CustomPainter {
  const _Hills(this.dark);
  final bool dark;

  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 400, size.height / 225);
    Color shade(int day, int night) => Color(dark ? night : day);
    Paint fill(Color color) => Paint()..color = color;
    void shape(Path path, Color color) => c.drawPath(path, fill(color));
    void oval(double x, double y, double w, double h, Color color) =>
        c.drawOval(
          Rect.fromCenter(center: Offset(x, y), width: w, height: h),
          fill(color),
        );
    void line(
      double x,
      double y,
      double dx,
      double dy,
      double width,
      Color color,
    ) => c.drawLine(
      Offset(x, y),
      Offset(x + dx, y + dy),
      fill(color)
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round,
    );

    final sky = shade(0xffffcc96, 0xff434485);
    final sun = shade(0xfffff0b4, 0xffffe8b3);
    final ridge = shade(0xff4a9791, 0xff446099);
    final pine = shade(0xff11635d, 0xff263c63);
    final deep = shade(0xff123e44, 0xff181f42);
    final gleam = shade(0xfffff5dd, 0xffb7aadd);
    const bounds = Rect.fromLTWH(0, 0, 400, 225);
    c.clipRect(bounds);
    c.drawRect(
      bounds,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            shade(0xffffa37b, 0xff292652),
            sky,
            shade(0xffffdf93, 0xffe98a97),
          ],
          stops: const [0, .48, .8],
        ).createShader(bounds),
    );
    oval(158, 109, 158, 158, sun.withValues(alpha: .13));
    oval(158, 109, 130, 130, sun.withValues(alpha: .17));
    oval(158, 109, 107, 107, sun);
    if (dark) {
      for (final (x, y, r) in [
        (140.0, 83.0, 6.0),
        (149.0, 75.0, 3.0),
        (180.0, 109.0, 9.0),
      ]) {
        oval(x, y, r * 2, r * 2, const Color(0xffffd999));
      }
    }
    for (final (x, y, w) in [
      (36.0, 74.0, 68.0),
      (310.0, 36.0, 45.0),
      (207.0, 99.0, 64.0),
      (90.0, 112.0, 36.0),
    ]) {
      final cloud = gleam.withValues(alpha: dark ? .23 : .76);
      shape(
        Path()
          ..moveTo(x - w, y)
          ..quadraticBezierTo(x - w * .75, y - 4, x - w * .4, y - 4)
          ..cubicTo(
            x - w * .25,
            y - w * .28,
            x + w * .12,
            y - w * .34,
            x + w * .27,
            y - 6,
          )
          ..quadraticBezierTo(x + w * .6, y - 9, x + w, y)
          ..close(),
        cloud,
      );
      line(x - w * .35, y + 4, w * .8, 0, 1.8, cloud);
    }
    final random = math.Random(7);
    for (var i = 0; i < (dark ? 70 : 18); i++) {
      final x = random.nextDouble() * 400, y = random.nextDouble() * 112;
      if ((Offset(x, y) - const Offset(158, 109)).distance < 58) continue;
      final r = i % 6 == 0 ? 2.8 : .75;
      line(x - r, y, r * 2, 0, 1, gleam);
      line(x, y - r * 1.35, 0, r * 2.7, 1, gleam);
    }
    shape(
      Path()
        ..moveTo(0, 99)
        ..lineTo(42, 115)
        ..lineTo(78, 93)
        ..lineTo(136, 137)
        ..lineTo(203, 112)
        ..lineTo(222, 119)
        ..lineTo(274, 85)
        ..lineTo(314, 116)
        ..lineTo(372, 75)
        ..lineTo(400, 96)
        ..lineTo(400, 190)
        ..lineTo(0, 190)
        ..close(),
      shade(0xffe48964, 0xff856194),
    );
    shape(
      Path()
        ..moveTo(0, 86)
        ..cubicTo(80, 113, 80, 155, 190, 154)
        ..cubicTo(285, 152, 310, 88, 400, 109)
        ..lineTo(400, 185)
        ..lineTo(0, 185)
        ..close(),
      ridge,
    );
    // The lake catches the last strip of sunlight.
    c.drawRect(
      const Rect.fromLTWH(0, 155, 400, 70),
      fill(shade(0xff87cec0, 0xff6165a0)),
    );
    for (var i = 0; i < 34; i++) {
      final y = 157.0 + random.nextDouble() * 60;
      final x = 45.0 + random.nextDouble() * 265;
      line(
        x,
        y,
        random.nextDouble() * 24,
        0,
        1.4,
        gleam.withValues(alpha: .45),
      );
      if (i % 3 == 0) {
        line(
          126 + random.nextDouble() * 38,
          y,
          random.nextDouble() * 46,
          0,
          2,
          sun,
        );
      }
    }
    shape(
      Path()
        ..moveTo(0, 121)
        ..cubicTo(63, 128, 64, 158, 148, 165)
        ..lineTo(0, 165)
        ..close(),
      pine,
    );
    // Observatory dome, copper ribs and telescope.
    c.save();
    c.translate(300, 122);
    final wall = shade(0xffffedc5, 0xffcba6c8);
    const copper = Color(0xffe47542);
    c.drawRect(const Rect.fromLTWH(-30, -18, 60, 37), fill(wall));
    c.drawRect(
      const Rect.fromLTWH(6, -18, 24, 37),
      fill(shade(0xfff0ac75, 0xff916f9a)),
    );
    for (var x = -24.0; x < 30; x += 12) {
      c.drawRRect(
        RRect.fromLTRBR(x, -10, x + 5, 3, const Radius.circular(3)),
        fill(dark ? sun : deep),
      );
    }
    c.drawArc(
      const Rect.fromLTWH(-31, -49, 62, 62),
      math.pi,
      math.pi,
      true,
      fill(copper),
    );
    shape(
      Path()
        ..moveTo(-4, -49)
        ..quadraticBezierTo(-19, -42, -19, -18)
        ..lineTo(-31, -18)
        ..quadraticBezierTo(-30, -46, -4, -49),
      const Color(0xffffbb58),
    );
    shape(
      Path()
        ..moveTo(2, -49)
        ..quadraticBezierTo(18, -44, 17, -18)
        ..lineTo(31, -18)
        ..quadraticBezierTo(30, -46, 2, -49),
      const Color(0xffb84942),
    );
    line(-33, -18, 66, 0, 4, deep);
    c.translate(-15, -37);
    c.rotate(.52);
    line(-33, 0, 35, 0, 10, deep);
    line(-33, -5, 0, 10, 5, wall);
    line(-22, -3, 19, 0, 2, ridge);
    c.restore();
    shape(
      Path()
        ..moveTo(185, 174)
        ..cubicTo(237, 168, 242, 121, 312, 127)
        ..quadraticBezierTo(361, 128, 400, 103)
        ..lineTo(400, 175)
        ..close(),
      pine,
    );
    void tree(double x, double y, double h, Color color) {
      shape(
        Path()
          ..moveTo(x, y - h)
          ..lineTo(x + h * .14, y - h * .41)
          ..lineTo(x + h * .08, y - h * .44)
          ..lineTo(x + h * .21, y)
          ..lineTo(x - h * .21, y)
          ..lineTo(x - h * .08, y - h * .44)
          ..lineTo(x - h * .14, y - h * .41)
          ..close(),
        color,
      );
    }

    for (var i = 0; i < 13; i++) {
      tree(i * 6, 140 + i * 1.6, 14 + random.nextDouble() * 39, pine);
      tree(336 + i * 6, 130 - i * 1.5, 26 + random.nextDouble() * 47, pine);
    }
    shape(
      Path()
        ..moveTo(0, 145)
        ..cubicTo(96, 147, 118, 242, 249, 193)
        ..cubicTo(340, 167, 325, 145, 400, 145)
        ..lineTo(400, 225)
        ..lineTo(0, 225)
        ..close(),
      deep,
    );
    for (var i = 0; i < 10; i++) {
      tree(3 + i * 8, 169 + i * 2, 17 + random.nextDouble() * 43, deep);
      tree(340 + i * 8, 177 - i * 2, 28 + random.nextDouble() * 46, deep);
    }
    for (var i = 0; i < 80; i++) {
      final x = random.nextDouble() * 400;
      final y = 172 + random.nextDouble() * 52;
      if (y < 216 - (x - 190).abs() * .22) continue;
      line(x, y, 2, -4, 2, i % 5 == 0 ? sun : ridge);
    }
    // A looping flight path leads the eye towards the telescope.
    final trail = Path()
      ..moveTo(-1, 40)
      ..cubicTo(60, 12, 126, 56, 86, 57)
      ..cubicTo(54, 58, 98, 2, 193, 44);
    for (final metric in trail.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 8) {
        c.drawPath(
          metric.extractPath(d, d + 3.5),
          fill(dark ? gleam : deep)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..strokeCap = StrokeCap.round,
        );
      }
    }
    c.translate(184, 17);
    const _Bird().paint(c, const Size.square(53));
  }

  @override
  bool shouldRepaint(_Hills oldDelegate) => oldDelegate.dark != dark;
}
