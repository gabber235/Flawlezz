/// Everything the lesson draws by hand: one pen line, used for the opening
/// picture, the mark that shows the tutor writing, the learner's words and
/// the thread that ties the turns of a notebook together.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'home_palette.dart';
import 'study.dart';

/// Strokes the part of [path] between [from] and [to] (0 to 1) with a width
/// that breathes, as a soft pen's does.
void drawInk(
  Canvas canvas,
  Path path,
  Color color,
  double width, {
  double from = 0,
  double to = 1,
}) {
  final pen = Paint()
    ..color = color
    ..strokeCap = StrokeCap.round;
  for (final metric in path.computeMetrics()) {
    final end = metric.length * to;
    var at = metric.length * from;
    var last = metric.getTangentForOffset(at)?.position;
    while (at < end && last != null) {
      at = math.min(at + 2.5, end);
      final next = metric.getTangentForOffset(at)?.position;
      if (next == null) break;
      pen.strokeWidth =
          width * (.92 + .24 * math.sin(at * .043) * math.sin(at * .019 + 1));
      canvas.drawLine(last, next, pen);
      last = next;
    }
  }
}

/// A smooth curve through every one of [points].
Path _through(List<Offset> points) {
  final path = Path()..moveTo(points.first.dx, points.first.dy);
  for (var i = 0; i < points.length - 1; i++) {
    final a = points[math.max(i - 1, 0)], b = points[i], c = points[i + 1];
    final d = points[math.min(i + 2, points.length - 1)];
    final out = b + (c - a) / 6, into = c - (d - b) / 6;
    path.cubicTo(out.dx, out.dy, into.dx, into.dy, c.dx, c.dy);
  }
  return path;
}

/// Points of a row of joined up loops from [from] to [to] that settle into a
/// straight line.
List<Offset> _script(Offset from, Offset to, int loops, double height) => [
  for (var i = 0; i <= loops * 12; i++)
    () {
      final at = i / (loops * 12);
      final turn = i / 12 * math.pi * 2;
      final size = height * math.min(1, (1 - at) * 1.6);
      return Offset.lerp(from, to, at)! +
          Offset(
            size * .75 * math.sin(turn),
            -size * (1 - math.cos(turn)) * .75,
          );
    }(),
];

/// The end of the pen line drawn so far.
Offset _tip(Path path, double at) {
  final metric = path.computeMetrics().first;
  return metric.getTangentForOffset(metric.length * at)!.position;
}

/// A pencil standing with its point on [tip].
void _pencil(Canvas canvas, Study study, Offset tip, double scale) {
  final outline = study.dark ? study.paper : study.ink;
  final edge = Paint()
    ..color = outline
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2 / math.sqrt(scale)
    ..strokeJoin = StrokeJoin.round;
  void part(Path shape, Color color) => canvas
    ..drawPath(shape, Paint()..color = color)
    ..drawPath(shape, edge);
  canvas
    ..save()
    ..translate(tip.dx, tip.dy)
    ..rotate(.36)
    ..scale(scale);
  part(
    Path()
      ..moveTo(0, 0)
      ..lineTo(-7.5, -20)
      ..lineTo(7.5, -20)
      ..close(),
    const Color(0xffffe3bf),
  );
  canvas.drawPath(
    Path()
      ..moveTo(0, 0)
      ..lineTo(-3, -8)
      ..lineTo(3, -8)
      ..close(),
    Paint()..color = outline,
  );
  part(Path()..addRect(const Rect.fromLTRB(-7.5, -88, 7.5, -20)), study.gold);
  canvas.drawLine(
    const Offset(2.4, -86),
    const Offset(2.4, -22),
    Paint()
      ..color = outline.withValues(alpha: .3)
      ..strokeWidth = 1.6,
  );
  part(Path()..addRect(const Rect.fromLTRB(-7.5, -96, 7.5, -88)), study.accent);
  part(
    Path()..addRRect(
      RRect.fromRectAndCorners(
        const Rect.fromLTRB(-7.5, -109, 7.5, -96),
        topLeft: const Radius.circular(6),
        topRight: const Radius.circular(6),
      ),
    ),
    const Color(0xfff29c86),
  );
  canvas.restore();
}

/// A tangle that a pencil draws out into one line in an open notebook. It
/// names no subject, so it can open any lesson. It draws itself once.
class LessonScene extends StatelessWidget {
  const LessonScene({super.key});

  static const aspect = 400 / 300;

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: AspectRatio(
          aspectRatio: aspect,
          child: TweenAnimationBuilder<double>(
            tween: Tween(
              begin: MediaQuery.disableAnimationsOf(context) ? 1 : 0,
              end: 1,
            ),
            duration: const Duration(milliseconds: 2600),
            curve: Curves.easeInOutSine,
            builder: (_, drawn, _) =>
                CustomPaint(painter: _ScenePainter(study, drawn)),
          ),
        ),
      ),
    );
  }
}

class _ScenePainter extends CustomPainter {
  const _ScenePainter(this.study, this.drawn);
  final Study study;
  final double drawn;

  static final _line = _through([
    // Ellipses that keep turning, so no two loops lie on each other.
    for (var i = 0; i <= 150; i++)
      () {
        final a = i / 150 * math.pi * 14 + 1;
        final tilt = i / 150 * math.pi * 1.7;
        final wide = .76 + .28 * math.sin(a * .61 + 2);
        final long = 76 * wide * math.cos(a), short = 50 * wide * math.sin(a);
        return Offset(
          114 +
              7 * math.sin(a * .37) +
              long * math.cos(tilt) -
              short * math.sin(tilt),
          106 +
              7 * math.cos(a * .29) +
              long * math.sin(tilt) +
              short * math.cos(tilt),
        );
      }(),
    const Offset(178, 150),
    const Offset(214, 146),
    const Offset(242, 118),
    const Offset(238, 86),
    const Offset(212, 80),
    const Offset(202, 106),
    const Offset(226, 134),
    const Offset(264, 150),
    const Offset(280, 182),
    const Offset(264, 214),
    ..._script(const Offset(268, 230), const Offset(356, 219), 6, 7),
  ]);

  static final _cover = Path()
    ..moveTo(112, 206)
    ..quadraticBezierTo(180, 196, 244, 226)
    ..quadraticBezierTo(306, 190, 376, 196)
    ..lineTo(397, 263)
    ..cubicTo(342, 252, 282, 262, 241, 291)
    ..cubicTo(206, 264, 150, 259, 96, 273)
    ..close();
  static final _left = Path()
    ..moveTo(244, 214)
    ..cubicTo(214, 189, 160, 185, 119, 200)
    ..lineTo(106, 262)
    ..cubicTo(152, 247, 210, 252, 241, 279)
    ..close();
  static final _right = Path()
    ..moveTo(244, 214)
    ..cubicTo(272, 187, 324, 178, 370, 190)
    ..lineTo(386, 251)
    ..cubicTo(336, 240, 282, 249, 241, 279)
    ..close();

  /// A disc cut out by hand.
  static Path _patch(Offset centre, double radius, double turn) =>
      Path()..addPolygon([
        for (var i = 0; i < 72; i++)
          () {
            final a = i * math.pi / 36;
            return centre +
                Offset.fromDirection(
                  a,
                  radius *
                      (1 +
                          .045 * math.sin(a * 2 + turn) +
                          .025 * math.sin(a * 3 - turn)),
                );
          }(),
      ], true);
  static final _sun = _patch(const Offset(136, 88), 60, .4);
  static final _shade = _patch(const Offset(76, 138), 46, 2);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 400, size.height / 300);
    canvas
      ..drawPath(_shade, Paint()..color = study.blush)
      ..drawPath(_sun, Paint()..color = study.gold)
      ..drawPath(_cover, Paint()..color = study.accent);
    drawInk(canvas, _cover, study.ink, 2.3);
    // The paper block sits a little off its outline, like a two colour print.
    for (final page in [_left, _right]) {
      canvas.drawPath(
        page.shift(const Offset(0, 5)),
        Paint()..color = study.line,
      );
      canvas.drawPath(page, Paint()..color = study.paper);
      drawInk(canvas, page, study.ink, 2.3);
    }
    drawInk(canvas, _line, study.ink, 2.7, to: drawn);
    _pencil(canvas, study, _tip(_line, drawn), 1);
  }

  @override
  bool shouldRepaint(_ScenePainter old) =>
      old.drawn != drawn || old.study.dark != study.dark;
}

/// A pencil that writes a stroke, rests, and writes the next one. It moves
/// only while the tutor is at work, so remove it when a reply ends.
class WritingPencil extends StatefulWidget {
  const WritingPencil({super.key, this.width = 84});
  final double width;

  @override
  State<WritingPencil> createState() => _WritingPencilState();
}

class _WritingPencilState extends State<WritingPencil>
    with SingleTickerProviderStateMixin {
  // The first third lifts the pencil back to the start of the line.
  static const _lift = .3;
  late final stroke = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
    value: _lift,
  );
  Timer? rest;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    rest?.cancel();
    if (MediaQuery.disableAnimationsOf(context)) {
      stroke.value = 1;
      return;
    }
    stroke.forward();
    // The pause between strokes also lets the screen go idle.
    rest = Timer.periodic(
      const Duration(milliseconds: 1900),
      (_) => stroke.forward(from: 0),
    );
  }

  @override
  void dispose() {
    rest?.cancel();
    stroke.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size(widget.width, 40),
        painter: _WritingPainter(Study.of(context), stroke),
      ),
    ),
  );
}

class _WritingPainter extends CustomPainter {
  _WritingPainter(this.study, this.stroke) : super(repaint: stroke);
  final Study study;
  final Animation<double> stroke;

  @override
  void paint(Canvas canvas, Size size) {
    const lift = _WritingPencilState._lift;
    final end = size.width - 18;
    final foot = size.height - 6;
    final line = _through(
      _script(Offset(6, foot), Offset(end, foot), size.width ~/ 19, 8),
    );
    final v = stroke.value;
    final lifting = v < lift;
    final to = lifting ? 1.0 : (v - lift) / (1 - lift);
    drawInk(
      canvas,
      line,
      study.accent,
      2.4,
      from: lifting ? v / lift : 0,
      to: to,
    );
    final tip = lifting
        ? Offset.lerp(_tip(line, 1), _tip(line, 0), v / lift)! -
              Offset(0, 5 * math.sin(v / lift * math.pi))
        : _tip(line, to);
    _pencil(canvas, study, tip, .28);
  }

  @override
  bool shouldRepaint(_WritingPainter old) => old.study.dark != study.dark;
}

/// One pen stroke along the longer side of its box: beside the learner's
/// words, or under the line they write on.
class PenStroke extends StatelessWidget {
  const PenStroke({super.key, required this.color, this.width = 2.6});
  final Color color;
  final double width;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.infinite,
      painter: _StrokePainter(color, width),
    ),
  );
}

class _StrokePainter extends CustomPainter {
  const _StrokePainter(this.color, this.width);
  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final across = size.width >= size.height;
    final length = across ? size.width : size.height;
    final middle = (across ? size.height : size.width) / 2;
    if (length <= width * 2) return;
    final steps = math.max(3, length ~/ 36);
    drawInk(
      canvas,
      _through([
        for (var i = 0; i <= steps; i++)
          () {
            final along = width + (length - width * 2) * i / steps;
            final off = middle + math.sin(i * 1.9 + 1);
            return across ? Offset(along, off) : Offset(off, along);
          }(),
      ]),
      color,
      width,
    );
  }

  @override
  bool shouldRepaint(_StrokePainter old) =>
      old.color != color || old.width != width;
}

/// The stretch of thread beside one turn, and its knot. Neighbouring turns
/// meet at the same point, so the pieces read as one line.
class TurnThread extends StatelessWidget {
  const TurnThread({
    super.key,
    required this.first,
    required this.last,
    required this.current,
  });
  final bool first, last, current;

  static const knot = 27.0;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _ThreadPainter(Study.of(context), first, last, current),
  );
}

class _ThreadPainter extends CustomPainter {
  const _ThreadPainter(this.study, this.first, this.last, this.current);
  final Study study;
  final bool first, last, current;

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    final knot = Offset(x, TurnThread.knot);
    void thread(Offset a, Offset b, double sway) => drawInk(
      canvas,
      Path()
        ..moveTo(a.dx, a.dy)
        ..cubicTo(
          a.dx + sway,
          a.dy + (b.dy - a.dy) * .35,
          b.dx - sway,
          a.dy + (b.dy - a.dy) * .65,
          b.dx,
          b.dy,
        ),
      study.lavender,
      2.2,
    );
    if (!first) thread(Offset(x, 0), knot, 0);
    if (!last) thread(knot, Offset(x, size.height), 9);
    canvas
      ..drawCircle(
        knot,
        current ? 9 : 6,
        Paint()..color = current ? study.gold : study.paper,
      )
      ..drawCircle(
        knot,
        current ? 9 : 6,
        Paint()
          ..color = current ? study.ink : study.lavender
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      );
  }

  @override
  bool shouldRepaint(_ThreadPainter old) =>
      old.study.dark != study.dark ||
      old.first != first ||
      old.last != last ||
      old.current != current;
}
