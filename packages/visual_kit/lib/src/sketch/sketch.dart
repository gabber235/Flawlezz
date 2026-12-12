import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../stage/palette.dart';
import '../stage/stage.dart';

/// A path in scene units that knows its length, so things can travel along
/// it ([at]) and be drawn partly ([upTo]). Built from points, a quadratic or
/// a cubic curve.
@immutable
class SketchPath {
  SketchPath.points(List<Offset> points)
    : assert(points.length >= 2),
      _points = List.unmodifiable(points),
      _lengths = _cumulative(points);

  /// A cubic Bézier from [a] to [b] with control points [c1] and [c2].
  factory SketchPath.cubic(Offset a, Offset c1, Offset c2, Offset b) {
    const n = 64;
    return SketchPath.points([
      for (var i = 0; i <= n; i++) _cubicAt(a, c1, c2, b, i / n),
    ]);
  }

  /// A quadratic Bézier from [a] to [b] bending towards [c].
  factory SketchPath.quadratic(Offset a, Offset c, Offset b) =>
      SketchPath.cubic(a, a + (c - a) * (2 / 3), b + (c - b) * (2 / 3), b);

  final List<Offset> _points;
  final List<double> _lengths;

  List<Offset> get points => _points;
  double get length => _lengths.last;
  Offset get start => _points.first;
  Offset get end => _points.last;

  /// The point a fraction [t] (0 to 1) of the way along, by length.
  Offset at(double t) {
    final d = t.clamp(0.0, 1.0) * length;
    var i = 1;
    while (i < _lengths.length - 1 && _lengths[i] < d) {
      i++;
    }
    final seg = _lengths[i] - _lengths[i - 1];
    final f = seg == 0 ? 0.0 : (d - _lengths[i - 1]) / seg;
    return Offset.lerp(_points[i - 1], _points[i], f)!;
  }

  /// The direction of travel at [t], in radians.
  double angleAt(double t) {
    final a = at((t - .01).clamp(0, 1)), b = at((t + .01).clamp(0, 1));
    return math.atan2(b.dy - a.dy, b.dx - a.dx);
  }

  /// The first [t] of the path.
  SketchPath upTo(double t) {
    final d = t.clamp(0.0, 1.0) * length;
    final pts = <Offset>[_points.first];
    for (var i = 1; i < _points.length && _lengths[i] < d; i++) {
      pts.add(_points[i]);
    }
    pts.add(at(t));
    if (pts.length < 2) pts.add(pts.first);
    return SketchPath.points(pts);
  }

  SketchPath shifted(Offset by) =>
      SketchPath.points([for (final p in _points) p + by]);

  SketchPath get reversed => SketchPath.points(_points.reversed.toList());

  Path toPath({bool close = false}) {
    final p = Path()..moveTo(_points.first.dx, _points.first.dy);
    for (final q in _points.skip(1)) {
      p.lineTo(q.dx, q.dy);
    }
    if (close) p.close();
    return p;
  }

  static Offset _cubicAt(Offset a, Offset b, Offset c, Offset d, double t) {
    final u = 1 - t;
    return a * (u * u * u) +
        b * (3 * u * u * t) +
        c * (3 * u * t * t) +
        d * (t * t * t);
  }

  static List<double> _cumulative(List<Offset> pts) {
    final out = <double>[0];
    for (var i = 1; i < pts.length; i++) {
      out.add(out.last + (pts[i] - pts[i - 1]).distance);
    }
    return out;
  }
}

enum FillKind { solid, vertical, horizontal, radial }

/// How a shape is filled: one colour, a gradient top to bottom or left to
/// right, or a radial glow from [a] at the centre to [b] at the edge.
@immutable
class Fill {
  const Fill.solid(Color c) : kind = FillKind.solid, a = c, b = c;
  const Fill.vertical(this.a, this.b) : kind = FillKind.vertical;
  const Fill.horizontal(this.a, this.b) : kind = FillKind.horizontal;

  /// A glow: [c] at the centre fading to transparent.
  Fill.radial(Color c, [Color? edge])
    : kind = FillKind.radial,
      a = c,
      b = edge ?? c.withValues(alpha: 0);

  final FillKind kind;
  final Color a, b;

  void apply(Paint paint, Rect bounds) {
    switch (kind) {
      case FillKind.solid:
        paint.color = a;
      case FillKind.vertical:
        paint.shader = ui.Gradient.linear(
          bounds.topCenter,
          bounds.bottomCenter,
          [a, b],
        );
      case FillKind.horizontal:
        paint.shader = ui.Gradient.linear(
          bounds.centerLeft,
          bounds.centerRight,
          [a, b],
        );
      case FillKind.radial:
        paint.shader = ui.Gradient.radial(
          bounds.center,
          bounds.shortestSide / 2,
          [a, b],
        );
    }
  }
}

enum _ShapeKind { circle, oval, box, line, path, polygon }

/// One drawn shape in scene units. The free drawing layer: anything the kit
/// has no object for is drawn from these.
///
/// [glow] is a halo radius in units, scaled by how much the stage glows
/// (strong at night, faint by day). [shadow] throws a soft drop shadow when
/// the stage has daylight. [turn] rotates the shape by radians around [pivot].
@immutable
class Shape {
  const Shape.circle(
    Offset center,
    double radius, {
    this.fill,
    this.stroke,
    this.strokeWidth = 1.5,
    this.dash,
    this.opacity = 1,
    this.glow = 0,
    this.shadow = false,
    this.turn = 0,
    this.pivot,
  }) : _kind = _ShapeKind.circle,
       _a = center,
       _b = Offset.zero,
       _r = radius,
       _r2 = radius,
       _path = null,
       _points = null,
       closed = true;

  const Shape.oval(
    Offset center,
    double rx,
    double ry, {
    this.fill,
    this.stroke,
    this.strokeWidth = 1.5,
    this.dash,
    this.opacity = 1,
    this.glow = 0,
    this.shadow = false,
    this.turn = 0,
    this.pivot,
  }) : _kind = _ShapeKind.oval,
       _a = center,
       _b = Offset.zero,
       _r = rx,
       _r2 = ry,
       _path = null,
       _points = null,
       closed = true;

  Shape.box(
    Rect rect, {
    double radius = 0,
    this.fill,
    this.stroke,
    this.strokeWidth = 1.5,
    this.dash,
    this.opacity = 1,
    this.glow = 0,
    this.shadow = false,
    this.turn = 0,
    this.pivot,
  }) : _kind = _ShapeKind.box,
       _a = rect.topLeft,
       _b = rect.bottomRight,
       _r = radius,
       _r2 = radius,
       _path = null,
       _points = null,
       closed = true;

  const Shape.line(
    Offset a,
    Offset b, {
    this.stroke,
    this.strokeWidth = 1.5,
    this.dash,
    this.opacity = 1,
    this.glow = 0,
    this.shadow = false,
    this.turn = 0,
    this.pivot,
  }) : _kind = _ShapeKind.line,
       _a = a,
       _b = b,
       _r = 0,
       _r2 = 0,
       _path = null,
       _points = null,
       fill = null,
       closed = false;

  const Shape.path(
    SketchPath path, {
    this.fill,
    this.stroke,
    this.strokeWidth = 1.5,
    this.dash,
    this.opacity = 1,
    this.glow = 0,
    this.shadow = false,
    this.closed = false,
    this.turn = 0,
    this.pivot,
  }) : _kind = _ShapeKind.path,
       _a = Offset.zero,
       _b = Offset.zero,
       _r = 0,
       _r2 = 0,
       _path = path,
       _points = null;

  const Shape.polygon(
    List<Offset> points, {
    this.fill,
    this.stroke,
    this.strokeWidth = 1.5,
    this.dash,
    this.opacity = 1,
    this.glow = 0,
    this.shadow = false,
    this.turn = 0,
    this.pivot,
  }) : _kind = _ShapeKind.polygon,
       _a = Offset.zero,
       _b = Offset.zero,
       _r = 0,
       _r2 = 0,
       _path = null,
       _points = points,
       closed = true;

  final _ShapeKind _kind;
  final Offset _a, _b;
  final double _r, _r2;
  final SketchPath? _path;
  final List<Offset>? _points;

  final Fill? fill;
  final Color? stroke;
  final double strokeWidth;

  /// Dash and gap lengths in units, for a dashed stroke.
  final List<double>? dash;
  final double opacity, glow;
  final bool shadow, closed;
  final double turn;
  final Offset? pivot;

  Path _outline() {
    switch (_kind) {
      case _ShapeKind.circle:
        return Path()..addOval(Rect.fromCircle(center: _a, radius: _r));
      case _ShapeKind.oval:
        return Path()..addOval(
          Rect.fromCenter(center: _a, width: _r * 2, height: _r2 * 2),
        );
      case _ShapeKind.box:
        return Path()..addRRect(
          RRect.fromRectAndRadius(Rect.fromPoints(_a, _b), Radius.circular(_r)),
        );
      case _ShapeKind.line:
        return Path()
          ..moveTo(_a.dx, _a.dy)
          ..lineTo(_b.dx, _b.dy);
      case _ShapeKind.path:
        return _path!.toPath(close: closed);
      case _ShapeKind.polygon:
        final pts = _points!;
        final p = Path()..moveTo(pts.first.dx, pts.first.dy);
        for (final q in pts.skip(1)) {
          p.lineTo(q.dx, q.dy);
        }
        return p..close();
    }
  }

  void paint(Canvas canvas, StagePalette palette) {
    if (opacity <= 0) return;
    var outline = _outline();
    final bounds = outline.getBounds();
    canvas.save();
    if (turn != 0) {
      final c = pivot ?? bounds.center;
      canvas
        ..translate(c.dx, c.dy)
        ..rotate(turn)
        ..translate(-c.dx, -c.dy);
    }
    if (opacity < 1) {
      canvas.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, opacity));
    }
    final stroked = dash == null ? outline : dashed(outline, dash!);
    if (shadow && palette.dropShadow) {
      final sp = Paint()
        ..color = palette.shade
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
      canvas.save();
      canvas.translate(4, 7);
      if (fill != null) canvas.drawPath(outline, sp);
      if (fill == null && stroke != null) {
        canvas.drawPath(
          stroked,
          sp
            ..style = PaintingStyle.stroke
            ..strokeWidth = strokeWidth
            ..strokeCap = StrokeCap.round,
        );
      }
      canvas.restore();
    }
    final g = glow * palette.glow;
    if (g > 0) {
      final color = fill?.a ?? stroke ?? palette.gold;
      final gp = Paint()
        ..color = color.withValues(alpha: color.a * .55)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, g);
      if (fill != null) {
        canvas.drawPath(outline, gp);
      } else {
        canvas.drawPath(
          stroked,
          gp
            ..style = PaintingStyle.stroke
            ..strokeWidth = strokeWidth + g
            ..strokeCap = StrokeCap.round,
        );
      }
    }
    if (fill != null) {
      final fp = Paint()..isAntiAlias = true;
      fill!.apply(fp, bounds);
      canvas.drawPath(outline, fp);
    }
    if (stroke != null) {
      canvas.drawPath(
        stroked,
        Paint()
          ..color = stroke!
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
    if (opacity < 1) canvas.restore();
    canvas.restore();
  }
}

/// [path] cut into dashes of [pattern] (dash, gap, dash, gap...).
Path dashed(Path path, List<double> pattern) {
  final out = Path();
  for (final m in path.computeMetrics()) {
    var d = 0.0, i = 0;
    while (d < m.length) {
      final len = pattern[i % pattern.length];
      if (i.isEven) {
        out.addPath(m.extractPath(d, math.min(d + len, m.length)), Offset.zero);
      }
      d += len;
      i++;
    }
  }
  return out;
}

/// Free drawing: a list of [Shape]s painted in scene units, lit by the stage.
/// Fills the scene; it takes no touches.
class Sketch extends StatelessWidget {
  const Sketch(this.shapes, {super.key});
  final List<Shape> shapes;

  @override
  Widget build(BuildContext context) {
    final palette = SceneView.of(context).palette;
    return Positioned.fill(
      child: IgnorePointer(
        child: CustomPaint(painter: _SketchPainter(shapes, palette)),
      ),
    );
  }
}

class _SketchPainter extends CustomPainter {
  _SketchPainter(this.shapes, this.palette);
  final List<Shape> shapes;
  final StagePalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    for (final s in shapes) {
      s.paint(canvas, palette);
    }
  }

  @override
  bool shouldRepaint(_SketchPainter old) => true;
}
