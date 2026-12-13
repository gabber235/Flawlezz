// Line icons for the chat chrome, drawn so they need no icon font (tests and
// goldens render them exactly as the app does).
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

enum GlyphKind { mic, send, keyboard, back, outline, expand }

/// A small line icon in a [size] square.
class Glyph extends StatelessWidget {
  const Glyph(this.kind, {super.key, required this.color, this.size = 22});
  final GlyphKind kind;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _GlyphPainter(kind, color)),
  );
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.kind, this.color);
  final GlyphKind kind;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    canvas.scale(s);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    switch (kind) {
      case GlyphKind.mic:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(9, 3, 6, 11),
            const Radius.circular(3),
          ),
          p,
        );
        canvas.drawArc(
          const Rect.fromLTWH(5.5, 5, 13, 13),
          0,
          math.pi,
          false,
          p,
        );
        canvas.drawLine(const Offset(12, 18), const Offset(12, 21), p);
      case GlyphKind.send:
        canvas.drawLine(const Offset(12, 19), const Offset(12, 5), p);
        canvas.drawPath(
          Path()
            ..moveTo(6, 11)
            ..lineTo(12, 5)
            ..lineTo(18, 11),
          p,
        );
      case GlyphKind.keyboard:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(3, 6, 18, 12),
            const Radius.circular(2.5),
          ),
          p,
        );
        final dot = Paint()..color = color;
        for (final x in [7.0, 10.3, 13.6, 17.0]) {
          canvas.drawCircle(Offset(x, 10), 1, dot);
        }
        canvas.drawLine(const Offset(8.5, 14), const Offset(15.5, 14), p);
      case GlyphKind.back:
        canvas.drawPath(
          Path()
            ..moveTo(15, 5)
            ..lineTo(8, 12)
            ..lineTo(15, 19),
          p,
        );
      case GlyphKind.outline:
        for (final y in [6.0, 12.0, 18.0]) {
          canvas.drawCircle(Offset(5, y), 1.2, Paint()..color = color);
          canvas.drawLine(Offset(9, y), Offset(20, y), p);
        }
      case GlyphKind.expand:
        canvas.drawPath(
          Path()
            ..moveTo(14, 4)
            ..lineTo(20, 4)
            ..lineTo(20, 10)
            ..moveTo(10, 20)
            ..lineTo(4, 20)
            ..lineTo(4, 14),
          p,
        );
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.kind != kind || old.color != color;
}

/// A live waveform: bars whose heights come from [levels] (0 to 1).
class Waveform extends StatelessWidget {
  const Waveform({
    super.key,
    required this.levels,
    required this.color,
    this.height = 28,
  });
  final List<double> levels;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: levels.length * 6.0,
    child: CustomPaint(painter: _WavePainter(levels, color)),
  );
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.levels, this.color);
  final List<double> levels;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (final (i, l) in levels.indexed) {
      final x = i * 6.0 + 3, h = math.max(3.0, l * size.height);
      final c = size.height / 2;
      canvas.drawLine(Offset(x, c - h / 2), Offset(x, c + h / 2), p);
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) => true;
}
