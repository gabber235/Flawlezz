import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'home_palette.dart';
import 'study.dart';

/// Says over a whole page what dropping a file there does, while [shown].
class DropVeil extends StatelessWidget {
  const DropVeil({
    super.key,
    required this.shown,
    required this.title,
    required this.detail,
    required this.child,
    this.pictures = true,
    this.study,
  });
  final bool shown;
  final String title, detail;

  /// Whether a picture may be dropped here too, or only a text.
  final bool pictures;

  /// The colors of the page below, unless they are those of the theme.
  final Study? study;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      child,
      IgnorePointer(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: shown ? 1 : 0),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 190),
          curve: Curves.easeOutCubic,
          builder: (context, amount, _) => amount == 0
              ? const SizedBox.shrink()
              : Opacity(opacity: amount, child: _veil(context, amount)),
        ),
      ),
    ],
  );

  Widget _veil(BuildContext context, double amount) {
    final s = study ?? Study.of(context);
    return Material(
      color: s.paper.withValues(alpha: .94),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: CustomPaint(
          painter: _Stitches(s.lavender),
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Transform.translate(
                    offset: Offset(0, -14 * (1 - amount)),
                    child: _Papers(pictures: pictures),
                  ),
                  const SizedBox(height: 26),
                  Text(title, textAlign: TextAlign.center, style: s.title(32)),
                  const SizedBox(height: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Text(
                      detail,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: s.secondary,
                        fontSize: 18,
                        height: 1.4,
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

/// A page of writing, with a photo behind it where pictures are welcome.
class _Papers extends StatelessWidget {
  const _Papers({required this.pictures});
  final bool pictures;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 168,
    height: 124,
    child: Stack(
      alignment: Alignment.center,
      children: [
        if (pictures)
          Transform.translate(
            offset: const Offset(-34, 2),
            child: Transform.rotate(
              angle: -.16,
              child: const CustomPaint(size: Size(92, 100), painter: _Photo()),
            ),
          ),
        Transform.translate(
          offset: Offset(pictures ? 34 : 0, 0),
          child: Transform.rotate(
            angle: pictures ? .1 : -.05,
            child: const CustomPaint(size: Size(82, 108), painter: _Page()),
          ),
        ),
      ],
    ),
  );
}

void _card(Canvas canvas, RRect card) => canvas
  ..drawShadow(Path()..addRRect(card), const Color(0xff302139), 5, false)
  ..drawRRect(card, Paint()..color = const Color(0xfffffdfa));

class _Photo extends CustomPainter {
  const _Photo();

  @override
  void paint(Canvas canvas, Size size) {
    _card(
      canvas,
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(7)),
    );
    final view = Rect.fromLTRB(8, 8, size.width - 8, size.height - 22);
    canvas
      ..clipRRect(RRect.fromRectAndRadius(view, const Radius.circular(3)))
      ..drawRect(view, Paint()..color = const Color(0xffffdfce))
      ..drawCircle(
        view.topRight + const Offset(-21, 21),
        9,
        Paint()..color = const Color(0xffffb544),
      )
      ..drawOval(
        Rect.fromCenter(
          center: view.bottomLeft + const Offset(16, 9),
          width: 96,
          height: 58,
        ),
        Paint()..color = const Color(0xff8fc9b4),
      )
      ..drawOval(
        Rect.fromCenter(
          center: view.bottomRight + const Offset(-6, 14),
          width: 88,
          height: 50,
        ),
        Paint()..color = const Color(0xff11665c),
      );
  }

  @override
  bool shouldRepaint(_Photo old) => false;
}

class _Page extends CustomPainter {
  const _Page();

  @override
  void paint(Canvas canvas, Size size) {
    _card(
      canvas,
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(7)),
    );
    final ink = Paint()
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final wide = size.width - 28;
    for (final (i, part) in const [.62, 1.0, .9, 1.0, .74, .45].indexed) {
      final y = 20.0 + i * 14;
      canvas.drawLine(
        Offset(14, y),
        Offset(14 + wide * part, y),
        ink..color = i == 0 ? const Color(0xff8d74c9) : const Color(0xffd9cbd3),
      );
    }
  }

  @override
  bool shouldRepaint(_Page old) => false;
}

/// A stitched line around the place that takes the file.
class _Stitches extends CustomPainter {
  const _Stitches(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(26)),
      );
    final thread = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    for (final edge in path.computeMetrics()) {
      // A whole number of stitches, so the line closes evenly.
      final step = edge.length / max(1, (edge.length / 20).round());
      for (var at = 0.0; at < edge.length; at += step) {
        canvas.drawPath(edge.extractPath(at, at + step * .5), thread);
      }
    }
  }

  @override
  bool shouldRepaint(_Stitches old) => old.color != color;
}
