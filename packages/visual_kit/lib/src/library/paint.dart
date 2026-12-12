import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../board/marks.dart' show toneFill;
import '../stage/palette.dart';
import 'entry.dart';

/// How a subject is shown in one step: its tone, the parts pointed out
/// (part name to tone) and parameter values.
class SubjectLook {
  const SubjectLook({
    this.tone = 'main',
    this.focus = const {},
    this.params = const {},
  });
  final String tone;
  final Map<String, String> focus;
  final Map<String, double> params;
}

/// Draws [art] fitted into [r] (keeping its proportions, centred).
void paintSubject(
  Canvas canvas,
  SubjectArt art,
  Rect r,
  StagePalette p,
  SubjectLook look,
  double time,
) {
  final s = math.min(r.width / art.box.width, r.height / art.box.height);
  final w = art.box.width * s, h = art.box.height * s;
  final origin = Offset(r.center.dx - w / 2, r.center.dy - h / 2);
  if (art.ground) {
    final c = Offset(r.center.dx, origin.dy + h);
    final rect = Rect.fromCenter(center: c, width: w * .9, height: h * .12);
    canvas.drawOval(
      rect,
      Paint()
        ..shader = ui.Gradient.radial(c, rect.width / 2, [
          (p.isNight ? const Color(0xFF05041A) : const Color(0xFF3A3070))
              .withValues(alpha: p.isNight ? .5 : .2),
          const Color(0x00000000),
        ]),
    );
  }
  canvas.save();
  canvas.translate(origin.dx, origin.dy);
  canvas.scale(s);
  Color color(ColorRef c) {
    final base = switch (c.name) {
      '@tone' => toneFill(p, look.tone),
      '@ink' => p.ink,
      '@paper' => p.body,
      '@glow' => p.isNight ? const Color(0xFFFFF4C8) : const Color(0xFFFFFFFF),
      _ => p.isNight ? c.fixed!.$2 : c.fixed!.$1,
    };
    return base.withValues(alpha: base.a * c.alpha);
  }

  Paint paintOf(ArtPaint a, double opacity) {
    final paint = Paint()..isAntiAlias = true;
    if (a.color case final c?) {
      final col = color(c);
      paint.color = col.withValues(alpha: col.a * opacity);
    } else {
      final colors = [
        for (final (c, _) in a.stops)
          color(c).withValues(alpha: color(c).a * opacity),
      ];
      final stops = [for (final (_, t) in a.stops) t.clamp(0.0, 1.0)];
      if (a.linear case (final from, final to)) {
        paint.shader = ui.Gradient.linear(from, to, colors, stops);
      } else if (a.radial case (final c, final rad)) {
        paint.shader = ui.Gradient.radial(c, rad, colors, stops);
      }
    }
    return paint;
  }

  for (final shape in art.shapes) {
    var opacity = shape.opacity;
    canvas.save();
    if (shape.change case final ch?) {
      final param = art.params[ch.param]!;
      final v = look.params[ch.param] ?? param.value;
      final t = param.max == param.min
          ? 0.0
          : ((v - param.min) / (param.max - param.min)).clamp(0.0, 1.0);
      double lerp((double, double) x) => x.$1 + (x.$2 - x.$1) * t;
      if (ch.translate case (final a, final b)) {
        final d = Offset.lerp(a, b, t)!;
        canvas.translate(d.dx, d.dy);
      }
      canvas.translate(ch.origin.dx, ch.origin.dy);
      if (ch.rotate case final x?) canvas.rotate(lerp(x) * math.pi / 180);
      if (ch.scale case final x?) canvas.scale(lerp(x));
      canvas.translate(-ch.origin.dx, -ch.origin.dy);
      if (ch.opacity case final x?) opacity *= lerp(x).clamp(0, 1);
    }
    if (shape.motion case final mo? when time > 0) {
      final phase = time * 2 * math.pi / mo.period;
      canvas.translate(mo.origin.dx, mo.origin.dy);
      switch (mo.kind) {
        case 'pulse':
          final k = 1 + mo.amount * (.5 + .5 * math.sin(phase));
          canvas.scale(k);
        case 'sway':
          canvas.rotate(mo.amount * math.sin(phase) * math.pi / 180);
        case 'spin':
          canvas.rotate(phase * (mo.amount >= 0 ? 1 : -1));
        case 'bob':
          canvas.translate(0, mo.amount * math.sin(phase));
        case 'flicker':
          opacity *= 1 - mo.amount * (.5 + .5 * math.sin(phase * 1.7));
      }
      canvas.translate(-mo.origin.dx, -mo.origin.dy);
    }
    if (opacity > .005) {
      final blur = shape.blur > 0
          ? MaskFilter.blur(BlurStyle.normal, shape.blur)
          : null;
      if (shape.fill case final f?) {
        canvas.drawPath(shape.path, paintOf(f, opacity)..maskFilter = blur);
      }
      if (shape.stroke case final st?) {
        canvas.drawPath(
          shape.path,
          paintOf(st, opacity)
            ..style = PaintingStyle.stroke
            ..strokeWidth = shape.width
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..maskFilter = blur,
        );
      }
      // A pointed out part glows in its tone and gets a crisp rim.
      final focus = shape.part == null ? null : look.focus[shape.part];
      if (focus != null && shape.fill != null && shape.blur == 0) {
        final c = toneFill(p, focus);
        canvas.drawPath(
          shape.path,
          Paint()..color = c.withValues(alpha: .28 * opacity),
        );
        canvas.drawPath(
          shape.path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 10 / s
            ..color = c.withValues(alpha: .45 * opacity)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, 6 / s),
        );
        canvas.drawPath(
          shape.path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3 / s
            ..color = c.withValues(alpha: opacity),
        );
      }
    }
    canvas.restore();
  }
  canvas.restore();
}

/// Where [art]'s point [name] lands when drawn into [r].
Offset? subjectPoint(SubjectArt art, Rect r, String name) {
  final q = art.point(name);
  if (q == null) return null;
  final s = math.min(r.width / art.box.width, r.height / art.box.height);
  final w = art.box.width * s, h = art.box.height * s;
  return Offset(r.center.dx - w / 2 + q.dx * s, r.center.dy - h / 2 + q.dy * s);
}

/// The rect [art] fills when fitted into [r].
Rect subjectRect(SubjectArt art, Rect r) {
  final s = math.min(r.width / art.box.width, r.height / art.box.height);
  return Rect.fromCenter(
    center: r.center,
    width: art.box.width * s,
    height: art.box.height * s,
  );
}
