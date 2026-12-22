/// What a question draws by hand: the loop round a chosen answer, the thread
/// through an order, and the paper slips both are written on.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'lesson_ink.dart';
import 'study.dart';

/// A slip of paper on a solid edge. It goes down when pressed and stays down
/// while it is [chosen].
class PaperSlip extends StatelessWidget {
  const PaperSlip({
    super.key,
    this.chosen = false,
    this.pressed = false,
    this.hovered = false,
    this.focused = false,
    this.rise = 4,
    this.child,
  });
  final bool chosen, pressed, hovered, focused;
  final double rise;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    final edge = Color.lerp(study.line, study.ink, study.dark ? .12 : .16)!;
    final up = pressed || chosen ? 1.0 : rise;
    return AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : Duration(milliseconds: pressed ? 40 : 140),
      curve: Curves.easeOut,
      margin: EdgeInsets.only(top: rise - up, bottom: up),
      decoration: BoxDecoration(
        color: chosen
            ? Color.lerp(study.sheet, study.accent, .08)
            : hovered
            ? Color.lerp(study.sheet, study.gold, .12)
            : study.sheet,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: focused
              ? study.gold
              : chosen
              ? study.accent
              : edge,
          width: focused ? 3 : 1.4,
        ),
        boxShadow: [
          BoxShadow(color: chosen ? study.accent : edge, offset: Offset(0, up)),
        ],
      ),
      child: child,
    );
  }
}

/// A pen loop round [child], drawn when it becomes [closed]. It reaches past
/// the child, so leave [reach] free on every side.
class PenLoop extends StatelessWidget {
  const PenLoop({super.key, required this.closed, required this.child});
  final bool closed;
  final Widget child;

  static const reach = Offset(16, 11);

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: closed ? 1 : 0, end: closed ? 1 : 0),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : Duration(milliseconds: closed ? 440 : 120),
      curve: Curves.easeInOutSine,
      builder: (_, drawn, child) =>
          CustomPaint(painter: _LoopPainter(study.accent, drawn), child: child),
      child: child,
    );
  }
}

class _LoopPainter extends CustomPainter {
  const _LoopPainter(this.color, this.drawn);
  final Color color;
  final double drawn;

  @override
  void paint(Canvas canvas, Size size) {
    if (drawn == 0) return;
    final a = size.width / 2, b = size.height / 2;
    final wide = a + PenLoop.reach.dx - 3, tall = b + PenLoop.reach.dy - 3;
    // Rounder for one word, squarer for a paragraph, never through the text.
    var bend = 2.4;
    while (bend < 9 &&
        math.pow(a / wide, bend) + math.pow(b / tall, bend) > 1) {
      bend += .3;
    }
    double reach(double v) => v.sign * math.pow(v.abs(), 2 / bend).toDouble();
    final loop = Path();
    const steps = 96, start = -2.1, sweep = math.pi * 2 + .5;
    for (var i = 0; i <= steps; i++) {
      final at = i / steps;
      final angle = start + sweep * at;
      // The pen ends a little outside of where it began, so the ends cross.
      final drift = -1.5 + 4 * at;
      final x = a + (wide + drift) * reach(math.cos(angle));
      final y = b + (tall + drift) * reach(math.sin(angle)) - 2 * at + 1;
      i == 0 ? loop.moveTo(x, y) : loop.lineTo(x, y);
    }
    drawInk(canvas, loop, color, 2.6, to: drawn);
  }

  @override
  bool shouldRepaint(_LoopPainter old) =>
      old.drawn != drawn || old.color != color;
}

/// The thread beside one item of an order, with [place] in its knot. The knot
/// fills once the order is the learner's answer.
class OrderThread extends StatelessWidget {
  const OrderThread({
    super.key,
    required this.place,
    required this.last,
    required this.tied,
    required this.gap,
  });
  final int place;
  final bool last, tied;

  /// The space under the item, which the thread crosses to the next one.
  final double gap;

  static const width = 40.0;

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    return CustomPaint(
      painter: _ThreadPainter(study, place == 1, last, tied, gap),
      child: Padding(
        padding: EdgeInsets.only(bottom: gap),
        child: Center(
          child: Text(
            '$place',
            textScaler: MediaQuery.textScalerOf(
              context,
            ).clamp(maxScaleFactor: 1.3),
            style: study
                .title(16)
                .copyWith(color: tied ? _onGold : study.ink, letterSpacing: 0),
          ),
        ),
      ),
    );
  }
}

const _onGold = Color(0xff302139);

class _ThreadPainter extends CustomPainter {
  const _ThreadPainter(this.study, this.first, this.last, this.tied, this.gap);
  final Study study;
  final bool first, last, tied;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    final knot = Offset(x, (size.height - gap) / 2);
    final drop = size.height - knot.dy;
    // Upright where two rows meet, so the pieces read as one thread.
    final thread = Path();
    if (!first) {
      thread
        ..moveTo(x, 0)
        ..cubicTo(x, knot.dy * .4, x - 8, knot.dy * .6, x, knot.dy);
    }
    if (!last) {
      thread
        ..moveTo(x, knot.dy)
        ..cubicTo(
          x + 8,
          knot.dy + drop * .4,
          x,
          knot.dy + drop * .6,
          x,
          size.height,
        );
    }
    drawInk(canvas, thread, study.accent, 2.2);
    canvas
      ..drawCircle(knot, 15, Paint()..color = tied ? study.gold : study.sheet)
      ..drawCircle(
        knot,
        15,
        Paint()
          ..color = tied ? study.ink : study.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      );
  }

  @override
  bool shouldRepaint(_ThreadPainter old) =>
      old.study.dark != study.dark ||
      old.first != first ||
      old.last != last ||
      old.tied != tied ||
      old.gap != gap;
}
