import 'dart:ui';

import 'package:flutter/gestures.dart';

/// Claims a drag the moment it starts on something drawable, so a page behind
/// it does not scroll. Elsewhere the page keeps the touch.
class GrabRecognizer extends PanGestureRecognizer {
  GrabRecognizer({required this.grabs, super.debugOwner}) {
    dragStartBehavior = DragStartBehavior.down;
  }

  bool Function(Offset local) grabs;

  @override
  bool isPointerAllowed(PointerEvent event) =>
      grabs(event.localPosition) && super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

/// Points as the flat list of numbers a scene stores.
List<num> packPoints(List<Offset> points) => [
  for (final p in points) ...[p.dx, p.dy],
];

List<Offset> unpackPoints(Object? stored) => switch (stored) {
  final List flat => [
    for (var i = 0; i + 1 < flat.length; i += 2)
      Offset((flat[i] as num).toDouble(), (flat[i + 1] as num).toDouble()),
  ],
  _ => const [],
};

/// A round-jointed line through [points], as drawn.
Path strokePath(List<Offset> points) {
  final path = Path();
  if (points.isEmpty) return path;
  path.moveTo(points.first.dx, points.first.dy);
  for (var i = 1; i < points.length - 1; i++) {
    final a = points[i], middle = (a + points[i + 1]) / 2;
    path.quadraticBezierTo(a.dx, a.dy, middle.dx, middle.dy);
  }
  path.lineTo(points.last.dx, points.last.dy);
  return path;
}

void drawDashes(Canvas canvas, Offset from, Offset to, Paint paint) {
  final length = (to - from).distance;
  if (length == 0) return;
  final step = (to - from) / length;
  for (var at = 0.0; at < length; at += 11) {
    canvas.drawLine(
      from + step * at,
      from + step * (at + 6).clamp(0, length),
      paint,
    );
  }
}

/// Fast strokes can have just two samples. Hit-test the line between them.
bool touchesStroke(List<Offset> points, Offset at, double radius) {
  for (var i = 1; i < points.length; i++) {
    final start = points[i - 1], segment = points[i] - start;
    final toPoint = at - start;
    final dot = toPoint.dx * segment.dx + toPoint.dy * segment.dy;
    final t = segment.distanceSquared == 0
        ? 0.0
        : (dot / segment.distanceSquared).clamp(0.0, 1.0);
    if ((toPoint - segment * t).distanceSquared <= radius * radius) return true;
  }
  return false;
}
