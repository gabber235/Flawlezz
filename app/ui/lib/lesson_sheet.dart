import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'home_palette.dart';
import 'study.dart';

const _corner = Radius.circular(24);

/// The open page. Earlier turns lie under it, and moving to another turn
/// turns the leaf: forward lifts it away, back lays it down again.
class LessonSheet extends StatefulWidget {
  const LessonSheet({
    super.key,
    required this.order,
    required this.under,
    required this.child,
  });

  /// The turn on this page, or null before the first one.
  final int? order;

  /// How many turns lie under this page.
  final int under;
  final Widget child;

  @override
  State<LessonSheet> createState() => _LessonSheetState();
}

enum _Leaf { lifting, landing }

class _LessonSheetState extends State<LessonSheet>
    with SingleTickerProviderStateMixin {
  late final turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
    value: 1,
  );
  _Leaf leaf = _Leaf.lifting;

  @override
  void didUpdateWidget(LessonSheet old) {
    super.didUpdateWidget(old);
    if (old.order == widget.order || MediaQuery.disableAnimationsOf(context)) {
      return;
    }
    leaf = (widget.order ?? -1) > (old.order ?? -1)
        ? _Leaf.lifting
        : _Leaf.landing;
    turn.forward(from: 0);
  }

  @override
  void dispose() {
    turn.dispose();
    super.dispose();
  }

  /// The leaf swung [open] (0 flat, 1 upright) around its bound edge.
  Matrix4 _swing(double open) => open == 0
      ? Matrix4.identity()
      : (Matrix4.identity()
          ..setEntry(3, 2, .0006)
          ..rotateY(open * math.pi / 2));

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    final depth = math.min(widget.under, 4);
    return CustomPaint(
      painter: _StackPainter(study, depth),
      child: Padding(
        padding: EdgeInsets.only(right: depth * 3, bottom: depth * 3 + 3),
        child: AnimatedBuilder(
          animation: turn,
          child: widget.child,
          builder: (context, child) {
            final moving = turn.isAnimating;
            final lifting = leaf == _Leaf.lifting;
            final open = lifting
                ? Curves.easeInOutCubic.transform(turn.value)
                : 1 - Curves.easeOutCubic.transform(turn.value);
            return Stack(
              fit: StackFit.expand,
              children: [
                Transform(
                  alignment: Alignment.centerLeft,
                  transform: _swing(moving && !lifting ? open : 0),
                  child: child,
                ),
                if (moving && lifting)
                  IgnorePointer(
                    child: Transform(
                      alignment: Alignment.centerLeft,
                      transform: _swing(open),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Color.lerp(study.panel, study.line, open * .8),
                          borderRadius: const BorderRadius.all(_corner),
                          border: Border.all(color: study.line),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _StackPainter extends CustomPainter {
  const _StackPainter(this.study, this.depth);
  final Study study;
  final int depth;

  @override
  void paint(Canvas canvas, Size size) {
    final page = Rect.fromLTRB(
      0,
      0,
      size.width - depth * 3,
      size.height - depth * 3 - 3,
    );
    final edge = Paint()
      ..color = Color.lerp(study.panel, study.lavender, .27)!
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawShadow(
      Path()..addRRect(RRect.fromRectAndRadius(page, _corner)),
      Colors.black.withValues(alpha: study.dark ? .45 : .20),
      12,
      false,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        page.shift(Offset(depth * 3, depth * 3 + 3)),
        _corner,
      ),
      Paint()..color = edge.color,
    );
    for (var i = depth; i >= 0; i--) {
      final sheet = RRect.fromRectAndRadius(
        page.shift(Offset(i * 3, i * 3)),
        _corner,
      );
      canvas
        ..drawRRect(
          sheet,
          Paint()
            ..color = i == 0
                ? study.panel
                : Color.lerp(study.panel, study.lavender, .12)!,
        )
        ..drawRRect(sheet.deflate(.6), edge);
    }
    if (page.height < 240 || page.width < 280) return;
    final roomy = page.width >= 720;
    final guide = Paint()..color = study.lavender.withValues(alpha: .12);
    // Faint dot paper with a stitched spine and a folded ribbon.
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(page, _corner));
    for (double y = 15; y < page.height; y += 22) {
      for (double x = 15; x < page.width; x += 22) {
        canvas.drawCircle(Offset(x, y), .85, guide);
      }
    }
    if (roomy) {
      canvas.drawLine(
        const Offset(31, 0),
        Offset(31, page.height),
        guide..strokeWidth = 1,
      );
      for (double y = 32; y < page.height - 12; y += 35) {
        canvas.drawCircle(
          Offset(15, y),
          3.8,
          Paint()
            ..color = study.dark
                ? const Color(0xff211c38)
                : const Color(0xffe6d9cd),
        );
        canvas.drawLine(
          Offset(0, y),
          Offset(15, y),
          guide
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round,
        );
      }
    }
    final x = page.width - (roomy ? 76 : 40);
    final h = roomy ? 45.0 : 22.0;
    final w = roomy ? 14.0 : 8.0;
    canvas.drawPath(
      Path()
        ..moveTo(x - w, 0)
        ..lineTo(x + w, 0)
        ..lineTo(x + w, h)
        ..lineTo(x, h - w * .7)
        ..lineTo(x - w, h)
        ..close(),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xffee8654), Color(0xffffc66b)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Rect.fromLTWH(x - w, 0, 2 * w, h)),
    );
    canvas.drawLine(
      Offset(x - w + 4, 0),
      Offset(x - w + 4, h - 6),
      Paint()
        ..color = const Color(0xffffe6af)
        ..strokeWidth = 1.3,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StackPainter old) =>
      old.depth != depth || old.study.dark != study.dark;
}
