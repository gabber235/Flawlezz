import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'home_palette.dart';
import 'observatory.dart';
import 'study.dart';

/// A constellation in the shape of an open book. It draws itself once, then
/// twinkles now and then. While [searching] it keeps drawing itself again.
class BookStars extends StatefulWidget {
  const BookStars({super.key, this.searching = false, this.color});
  final bool searching;
  final Color? color;

  @override
  State<BookStars> createState() => _BookStarsState();
}

class _BookStarsState extends State<BookStars>
    with SingleTickerProviderStateMixin {
  late final time = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
  );
  Timer? rest;
  bool? still;
  bool drawn = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final now = MediaQuery.disableAnimationsOf(context);
    if (now == still) return;
    still = now;
    rest?.cancel();
    if (now) {
      time.value = 1;
      return;
    }
    time.forward(from: 0);
    // The pause between runs also lets the screen go idle.
    rest = Timer.periodic(
      Duration(milliseconds: widget.searching ? 2500 : 7000),
      (_) {
        if (!drawn) setState(() => drawn = true);
        time.forward(from: 0);
      },
    );
  }

  @override
  void dispose() {
    rest?.cancel();
    time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _StarsPainter(
          time,
          widget.color ?? Study.of(context).lavender,
          widget.searching
              ? _Stars.search
              : drawn
              ? _Stars.twinkle
              : _Stars.draw,
        ),
      ),
    ),
  );
}

enum _Stars { draw, search, twinkle }

class _StarsPainter extends CustomPainter {
  _StarsPainter(this.time, this.color, this.mode) : super(repaint: time);
  final Animation<double> time;
  final Color color;
  final _Stars mode;

  /// Around the cover from its top left corner. The third and eighth star are
  /// the two ends of the spine.
  static const _stars = [
    Offset(.03, .2),
    Offset(.26, .07),
    Offset(.5, .24),
    Offset(.74, .07),
    Offset(.97, .2),
    Offset(.97, .85),
    Offset(.74, .72),
    Offset(.5, .92),
    Offset(.26, .72),
    Offset(.03, .85),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final at = time.value;
    // A search first lets go of the last drawing.
    final fade = mode == _Stars.search && at < .16 ? 1 - at / .16 : 1.0;
    final drawn = switch (mode) {
      _Stars.twinkle => 1.0,
      _Stars.draw => Curves.easeInOut.transform(at),
      _Stars.search =>
        at < .16 ? 1.0 : Curves.easeInOut.transform((at - .16) / .84),
    };
    final unit = math.min(size.width / 92, size.height / 58);
    final points = [
      for (final star in _stars)
        Offset(star.dx * size.width, star.dy * size.height),
    ];
    final line = Paint()
      ..color = color.withValues(alpha: .55 * fade)
      ..strokeWidth = 1.1 * unit
      ..strokeCap = StrokeCap.round;
    void join(Offset from, Offset to, double part) {
      if (part > 0) canvas.drawLine(from, Offset.lerp(from, to, part)!, line);
    }

    final count = points.length;
    for (var i = 0; i < count; i++) {
      join(
        points[i],
        points[(i + 1) % count],
        (drawn * (count + 1) - i).clamp(0, 1),
      );
    }
    join(points[2], points[7], (drawn * (count + 1) - count).clamp(0, 1));

    for (final (i, point) in points.indexed) {
      final lit = (drawn * (count + 1) - i + 1).clamp(0.0, 1.0);
      final pulse = mode == _Stars.twinkle
          ? math.sin(((at * 2.2 - i / count).clamp(0, 1)) * math.pi)
          : 0.0;
      final radius = (i.isEven ? 3.4 : 2.7) * unit * lit * (1 + pulse * .6);
      canvas
        ..drawCircle(
          point,
          radius * 2.1,
          Paint()..color = color.withValues(alpha: (.14 + pulse * .16) * fade),
        )
        ..drawPath(
          Path()
            ..moveTo(point.dx, point.dy - radius * 1.5)
            ..quadraticBezierTo(point.dx, point.dy, point.dx + radius, point.dy)
            ..quadraticBezierTo(
              point.dx,
              point.dy,
              point.dx,
              point.dy + radius * 1.5,
            )
            ..quadraticBezierTo(point.dx, point.dy, point.dx - radius, point.dy)
            ..quadraticBezierTo(
              point.dx,
              point.dy,
              point.dx,
              point.dy - radius * 1.5,
            )
            ..close(),
          Paint()..color = color.withValues(alpha: fade),
        )
        ..drawCircle(
          point,
          radius * .42,
          Paint()..color = color.withValues(alpha: fade),
        );
    }
  }

  @override
  bool shouldRepaint(_StarsPainter old) =>
      old.color != color || old.mode != mode;
}

/// The reading ledge: a telescope, a lamp and the bird under the book of
/// stars. It stands on whatever is below it.
class ReadingLedge extends StatelessWidget {
  const ReadingLedge({super.key, this.searching = false});

  /// Whether the books are still on their way.
  final bool searching;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return ExcludeSemantics(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: AspectRatio(
            aspectRatio: 320 / 150,
            child: LayoutBuilder(
              builder: (context, box) {
                final unit = box.maxWidth / 320;
                return Stack(
                  children: [
                    Positioned.fill(
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: still ? 1 : 0, end: 1),
                        duration: still
                            ? Duration.zero
                            : const Duration(milliseconds: 1100),
                        curve: Curves.easeInOut,
                        builder: (context, glow, _) => CustomPaint(
                          painter: _LedgePainter(Study.of(context).dark, glow),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 98 * unit,
                      top: 3 * unit,
                      width: 88 * unit,
                      height: 55 * unit,
                      child: BookStars(
                        key: ValueKey(searching),
                        searching: searching,
                      ),
                    ),
                    Positioned(
                      left: 142 * unit,
                      bottom: -8 * unit,
                      child: FoldedBird(size: 66 * unit),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _LedgePainter extends CustomPainter {
  const _LedgePainter(this.dark, this.glow);
  final bool dark;
  final double glow;

  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 320, size.height / 150);
    Color shade(int day, int night) => Color(dark ? night : day);
    Paint fill(Color color) => Paint()..color = color;
    Paint stroke(Color color, double width) => fill(color)
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final metal = shade(0xff43345f, 0xffb9acd8);
    final brass = const Color(0xffffb544);

    // The telescope looks up at the stars.
    c
      ..drawLine(const Offset(58, 100), const Offset(36, 149), stroke(metal, 4))
      ..drawLine(const Offset(58, 100), const Offset(80, 149), stroke(metal, 4))
      ..drawLine(const Offset(58, 100), const Offset(58, 149), stroke(metal, 3))
      ..save()
      ..translate(58, 95)
      ..rotate(-.62);
    void tube(double from, double to, double half, Color color) {
      c
        ..drawRRect(
          RRect.fromLTRBR(from, -half, to, half, const Radius.circular(3)),
          fill(color),
        )
        ..drawRRect(
          RRect.fromLTRBR(from, 1, to, half, const Radius.circular(3)),
          fill(Colors.black.withValues(alpha: .16)),
        );
    }

    tube(-42, -26, 5, metal);
    tube(-28, 4, 8, shade(0xff7560ad, 0xff8f7cc9));
    tube(2, 42, 11, shade(0xff594590, 0xff6f5cab));
    tube(38, 46, 13, brass);
    c
      ..restore()
      ..drawCircle(const Offset(58, 99), 6, fill(brass));

    // The lamp leans over the bird and comes on as the ledge arrives.
    final beam = Path()
      ..moveTo(212, 58)
      ..lineTo(240, 77)
      ..lineTo(232, 150)
      ..lineTo(116, 150)
      ..close();
    c
      ..drawPath(
        beam,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [
              Color(0xffffe0a0).withValues(alpha: (dark ? .38 : .6) * glow),
              const Color(0x00ffe0a0),
            ],
          ).createShader(beam.getBounds()),
      )
      ..drawPath(
        Path()
          ..moveTo(272, 144)
          ..lineTo(286, 92)
          ..lineTo(238, 52),
        stroke(metal, 4.5),
      )
      ..drawCircle(const Offset(286, 92), 5, fill(brass))
      ..drawRRect(
        RRect.fromLTRBR(248, 142, 296, 150, const Radius.circular(4)),
        fill(shade(0xff594590, 0xff6f5cab)),
      )
      ..save()
      ..translate(230, 56)
      ..rotate(.62)
      ..drawCircle(
        const Offset(0, 12),
        8,
        fill(Color.lerp(metal, const Color(0xffffedbd), glow)!),
      )
      ..drawPath(
        Path()
          ..moveTo(-9, -16)
          ..lineTo(9, -16)
          ..lineTo(24, 13)
          ..lineTo(-24, 13)
          ..close(),
        fill(const Color(0xffe58a5a)),
      )
      ..drawPath(
        Path()
          ..moveTo(1, -16)
          ..lineTo(9, -16)
          ..lineTo(24, 13)
          ..lineTo(5, 13)
          ..close(),
        fill(const Color(0xffbd5a56)),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_LedgePainter old) => old.dark != dark || old.glow != glow;
}

/// The three steps from a loose text to a book on the shelf.
class AddingSteps extends StatelessWidget {
  const AddingSteps({super.key, required this.step});

  /// Counts from zero. Past the last step everything is lit.
  final int step;
  static const _names = ['Write', 'Check', 'Keep'];

  @override
  Widget build(BuildContext context) {
    final s = Study.of(context);
    final at = step.clamp(0, _names.length - 1);
    return Semantics(
      label: 'Step ${at + 1} of ${_names.length}: ${_names[at]}',
      excludeSemantics: true,
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 6,
        children: [
          for (final (i, name) in _names.indexed) ...[
            if (i > 0)
              Container(
                width: 22,
                height: 2,
                margin: const EdgeInsets.symmetric(horizontal: 9),
                decoration: BoxDecoration(
                  color: i <= step ? s.lavender : s.rim,
                  borderRadius: BorderRadius.circular(1),
                ),
              ),
            Icon(
              i < step
                  ? Icons.check_circle_rounded
                  : i == step
                  ? Icons.auto_awesome_rounded
                  : Icons.circle_outlined,
              size: 17,
              color: i <= step ? s.lavender : s.secondary,
            ),
            const SizedBox(width: 6),
            Text(
              name,
              style: TextStyle(
                color: i == step ? s.ink : s.secondary,
                fontSize: 15,
                fontWeight: i == step ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Brings a page in with a short rise. Its content is there from the start.
class PageArrival extends StatelessWidget {
  const PageArrival({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      builder: (context, at, child) => Opacity(
        opacity: at,
        child: Transform.translate(
          offset: Offset(0, 14 * (1 - at)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}
