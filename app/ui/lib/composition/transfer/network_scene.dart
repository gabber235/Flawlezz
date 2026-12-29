import 'dart:math' show pi;

import 'package:material_ui/material_ui.dart';

import '../../study.dart';
import 'network_model.dart';
import 'strokes.dart';

/// Paints the learner's own ink, and what it has come to mean on top of it.
class NetworkPainter extends CustomPainter {
  NetworkPainter({
    required this.study,
    required this.lesson,
    required this.selected,
    required this.packet,
  });

  final Study study;
  final NetworkLesson lesson;
  final String? selected;

  /// How far a packet has come along the route, from 0 to 1.
  final double? packet;

  List<Color> get _washes => study.dark
      ? const [Color(0xff2f6f68), Color(0xff7a5a2c), Color(0xff6b4470)]
      : const [Color(0xffbfe9de), Color(0xffffdf9f), Color(0xffe6cdf3)];

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / sheetWidth;
    canvas
      ..drawRect(Offset.zero & size, Paint()..color = study.sheet)
      ..save()
      ..scale(scale);
    final speck = Paint()..color = study.line;
    for (var x = 40.0; x < sheetWidth; x += 48) {
      for (var y = 40.0; y < sheetHeight; y += 48) {
        canvas.drawCircle(Offset(x, y), 2, speck);
      }
    }
    // Lines and letters stay readable when the sheet is shown small.
    final small = scale < .5;
    final weight = small ? .5 / scale : 1.0;
    Paint pen(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = width * weight;

    if (lesson.empty && lesson.ink.isEmpty) _drawingCue(canvas);

    final machines = lesson.machines;
    for (final link in lesson.links) {
      final points = link.placed(machines);
      final line = strokePath(points);
      if (link.id == selected) canvas.drawPath(line, pen(study.gold, 13));
      canvas.drawPath(line, pen(study.ink, 4.5));
      for (final (end, at) in [
        (link.ends.from, points.first),
        (link.ends.to, points.last),
      ]) {
        if (end != null) continue;
        canvas
          ..drawCircle(at, 9 * weight, Paint()..color = study.sheet)
          ..drawCircle(at, 9 * weight, pen(study.ink, 3));
      }
    }
    for (final (i, machine) in machines.values.indexed) {
      final loop = strokePath([for (final p in machine.ink) p + machine.moved]);
      if (machine.id == selected) canvas.drawPath(loop, pen(study.gold, 14));
      canvas
        ..drawPath(loop, Paint()..color = _washes[i % _washes.length])
        ..drawPath(loop, pen(study.ink, 4.5));
      final icon = machine.centre + Offset(0, small ? 0 : -26);
      _machine(canvas, machine.name, icon, pen);
      final label = TextPainter(
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
        maxLines: 2,
        ellipsis: '…',
        text: TextSpan(
          text: machine.name,
          style: TextStyle(
            fontFamily: Study.hand,
            fontWeight: FontWeight.w600,
            fontSize: 24 * weight,
            height: 1.05,
            color: study.ink,
          ),
        ),
      )..layout(maxWidth: machine.radius * (small ? 4 : 2.6));
      label
        ..paint(
          canvas,
          machine.centre +
              Offset(
                -label.width / 2,
                small ? machine.radius + 10 : 8 * weight,
              ),
        )
        ..dispose();
    }
    for (final stroke in lesson.ink.values) {
      canvas.drawPath(strokePath(stroke), pen(study.ink, 4.5));
    }
    if (packet case final at?) _packet(canvas, at, weight, pen);
    canvas.restore();
  }

  // A pencil midway through a stroke, so the faint marks read as an
  // invitation to draw rather than existing objects to select.
  void _drawingCue(Canvas canvas) {
    final pencil = Paint()
      ..color = study.muted.withValues(alpha: .5)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(
      Path()
        ..moveTo(361, 263)
        ..cubicTo(261, 257, 256, 422, 363, 420)
        ..cubicTo(478, 417, 456, 246, 347, 264)
        ..moveTo(442, 342)
        ..quadraticBezierTo(497, 333, 554, 342)
        ..moveTo(666, 272)
        ..cubicTo(558, 227, 508, 412, 626, 419)
        ..cubicTo(683, 423, 725, 366, 701, 309),
      pencil,
    );
    canvas
      ..save()
      ..translate(701, 309)
      ..rotate(-.82);
    void strip(
      double start,
      double end,
      double y,
      double height,
      Color color,
    ) => canvas.drawRect(
      Rect.fromLTWH(start, y, end - start, height),
      Paint()..color = color,
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(32, -14)
        ..lineTo(32, 14)
        ..close(),
      Paint()..color = const Color(0xffffdfad),
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(11, -5)
        ..lineTo(11, 5)
        ..close(),
      Paint()..color = study.ink,
    );
    strip(32, 139, -14, 28, const Color(0xffec8b30));
    strip(32, 139, -14, 17, const Color(0xffffba45));
    strip(32, 139, -14, 6, const Color(0xffffd477));
    strip(139, 151, -14, 28, const Color(0xff9789c6));
    strip(139, 151, -14, 7, const Color(0xffcbbdf5));
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        const Rect.fromLTWH(151, -14, 21, 28),
        topRight: const Radius.circular(6),
        bottomRight: const Radius.circular(6),
      ),
      Paint()..color = const Color(0xffee8d7b),
    );
    canvas.restore();
  }

  void _machine(
    Canvas canvas,
    String name,
    Offset at,
    Paint Function(Color, double) pen,
  ) {
    final edge = pen(study.ink, 3);
    final fill = Paint()..color = study.sheet;
    if (name == 'Laptop') {
      final display = RRect.fromRectAndRadius(
        Rect.fromCenter(center: at, width: 44, height: 29),
        const Radius.circular(4),
      );
      canvas
        ..drawRRect(display, fill)
        ..drawRRect(display, edge)
        ..drawLine(
          at + const Offset(-27, 19),
          at + const Offset(27, 19),
          pen(study.ink, 5),
        );
      return;
    }
    if (name == 'Database') {
      final top = Rect.fromCenter(
        center: at + const Offset(0, -13),
        width: 40,
        height: 13,
      );
      final barrel = Path()
        ..moveTo(top.left, top.center.dy)
        ..lineTo(top.left, top.center.dy + 26)
        ..arcTo(top.shift(const Offset(0, 26)), pi, -pi, false)
        ..lineTo(top.right, top.center.dy);
      canvas
        ..drawPath(barrel, fill)
        ..drawPath(barrel, edge)
        ..drawOval(top, fill)
        ..drawOval(top, edge)
        ..drawArc(top.shift(const Offset(0, 13)), 0, pi, false, edge);
      return;
    }
    at = at + const Offset(0, 12);
    for (final dy in const [-20.0, -4.0]) {
      final slot = RRect.fromRectAndRadius(
        Rect.fromCenter(center: at + Offset(0, dy), width: 46, height: 13),
        const Radius.circular(4),
      );
      canvas
        ..drawRRect(slot, Paint()..color = study.sheet)
        ..drawRRect(slot, pen(study.ink, 2.4))
        ..drawCircle(at + Offset(-15, dy), 2.6, Paint()..color = study.accent);
    }
  }

  void _packet(
    Canvas canvas,
    double at,
    double weight,
    Paint Function(Color, double) pen,
  ) {
    final way = routePoints(lesson);
    if (way.length < 2) return;
    final metric = strokePath(way).computeMetrics().first;
    final done = metric.length * at;
    canvas.drawPath(metric.extractPath(0, done), pen(study.gold, 9));
    final spot = metric.getTangentForOffset(done)!.position;
    final box = Rect.fromCenter(
      center: spot,
      width: 44 * weight,
      height: 30 * weight,
    );
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(6)),
        Paint()..color = study.gold,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(6)),
        pen(const Color(0xff302139), 3),
      )
      ..drawPath(
        Path()
          ..moveTo(box.left + 4, box.top + 5)
          ..lineTo(box.center.dx, box.center.dy + 3)
          ..lineTo(box.right - 4, box.top + 5),
        pen(const Color(0xff302139), 3),
      );
  }

  @override
  bool shouldRepaint(NetworkPainter old) => true;
}

/// The learner's own lines along the current route, end to end.
List<Offset> routePoints(NetworkLesson lesson) {
  final route = lesson.route;
  if (route == null) return const [];
  final machines = lesson.machines, links = lesson.links;
  final points = <Offset>[];
  for (var i = 1; i < route.length; i++) {
    final a = route[i - 1], b = route[i];
    final link = links.firstWhere(
      (link) => link.ends == (from: a, to: b) || link.ends == (from: b, to: a),
    );
    final placed = link.placed(machines);
    points.addAll(link.ends.from == a ? placed : placed.reversed);
    if (b != route.last) points.add(machines[b]!.centre);
  }
  return points;
}
