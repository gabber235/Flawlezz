import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../stage/palette.dart';
import '../stage/place.dart';
import 'props.dart';
import '../library/entry.dart';
import '../library/paint.dart';

/// What a resolved scene is drawn from: shapes in scene units, each with an
/// id so the same thing glides between steps instead of blinking.
enum MarkKind {
  subject,
  box,
  round,
  blob,
  atom,
  prop,
  link,
  token,
  frame,
  poly,
  dot,
  arrow,
  bar,
  seg,
  circle,
  rect,
  panel,
  track,

  /// A solid label backing on a line, edged in the line's tone.
  chip,
}

@immutable
class Mark {
  const Mark(
    this.id,
    this.kind,
    this.g, {
    this.tone = 'main',
    this.extra = '',
    this.opacity = 1,
    this.data,
  });
  final String id;
  final MarkKind kind;

  /// Geometry numbers; their meaning depends on [kind].
  final List<double> g;
  final String tone;

  /// Kind specific: a prop kind, an element, a link style, flags.
  final String extra;
  final double opacity;

  /// Kind specific data that is not numbers: a subject's drawing and look.
  final Object? data;

  Mark withOpacity(double o) =>
      Mark(id, kind, g, tone: tone, extra: extra, opacity: o, data: data);
}

/// Text in a resolved scene. Drawn as a real text widget so the layout
/// check can find it.
@immutable
class TextMark {
  const TextMark(
    this.id,
    this.text, {
    required this.x,
    required this.y,
    this.anchor = Alignment.center,
    this.role = TextRole.label,
    this.tone = '',
    this.onObject = false,
    this.onFill = false,
    this.maxWidth,
    this.maxLines = 1,
    this.opacity = 1,
    this.scale = 1,
  });
  final String id, text;
  final double x, y;
  final Alignment anchor;
  final TextRole role;

  /// Grows the role's size, for text inside a thing drawn larger.
  final double scale;

  /// '' for the role's own ink.
  final String tone;

  /// Drawn on a filled object: dark ink, no halo.
  final bool onObject;

  /// Placed on a filled area (a tinted region of a plot): drawn in the full
  /// ink of its role, as a faint ink would lose its contrast there.
  final bool onFill;
  final double? maxWidth;
  final int maxLines;
  final double opacity;

  TextMark withOpacity(double o) => TextMark(
    id,
    text,
    x: x,
    y: y,
    anchor: anchor,
    role: role,
    tone: tone,
    onObject: onObject,
    onFill: onFill,
    maxWidth: maxWidth,
    maxLines: maxLines,
    opacity: o,
    scale: scale,
  );

  TextMark at(double nx, double ny, double o) => TextMark(
    id,
    text,
    x: nx,
    y: ny,
    anchor: anchor,
    role: role,
    tone: tone,
    onObject: onObject,
    onFill: onFill,
    maxWidth: maxWidth,
    maxLines: maxLines,
    opacity: o,
    scale: scale,
  );
}

double _ease(double t) =>
    t < .5 ? 4 * t * t * t : 1 - math.pow(-2 * t + 2, 3) / 2;

/// The marks between step [a] (t = 0) and step [b] (t = 1): matching ids
/// glide, new ones fade in, gone ones fade out.
List<Mark> tweenMarks(List<Mark> a, List<Mark> b, double t) {
  if (t >= 1 || identical(a, b)) return b;
  final e = _ease(t.clamp(0, 1));
  final before = {for (final m in a) '${m.kind.name}:${m.id}': m};
  final out = <Mark>[];
  final used = <String>{};
  for (final m in b) {
    final key = '${m.kind.name}:${m.id}';
    final o = before[key];
    if (o != null && o.g.length == m.g.length && o.extra == m.extra) {
      used.add(key);
      out.add(
        Mark(
          m.id,
          m.kind,
          [for (var i = 0; i < m.g.length; i++) o.g[i] + (m.g[i] - o.g[i]) * e],
          tone: e < .5 ? o.tone : m.tone,
          extra: m.extra,
          opacity: o.opacity + (m.opacity - o.opacity) * e,
          data: m.data,
        ),
      );
    } else {
      if (o != null) used.add(key);
      out.add(m.withOpacity(m.opacity * ((e - .35) / .65).clamp(0, 1)));
    }
  }
  for (final m in a) {
    final key = '${m.kind.name}:${m.id}';
    if (used.contains(key)) continue;
    out.insert(0, m.withOpacity(m.opacity * (1 - e / .5).clamp(0, 1)));
  }
  return out;
}

List<TextMark> tweenTexts(List<TextMark> a, List<TextMark> b, double t) {
  if (t >= 1 || identical(a, b)) return b;
  final e = _ease(t.clamp(0, 1));
  final before = {for (final m in a) m.id: m};
  final out = <TextMark>[];
  final used = <String>{};
  for (final m in b) {
    final o = before[m.id];
    if (o != null && o.text == m.text) {
      used.add(m.id);
      out.add(m.at(o.x + (m.x - o.x) * e, o.y + (m.y - o.y) * e, m.opacity));
    } else {
      if (o != null) used.add(m.id);
      out.add(m.withOpacity(m.opacity * ((e - .45) / .55).clamp(0, 1)));
    }
  }
  for (final m in a) {
    if (used.contains(m.id)) continue;
    final o = m.opacity * (1 - e / .4).clamp(0, 1);
    if (o > 0) out.add(m.withOpacity(o));
  }
  return out;
}

/// The colour of a tone as a fill.
Color toneFill(StagePalette p, String tone) => switch (tone) {
  'accent' => p.gold,
  'good' => p.mint,
  'bad' => p.coral,
  'other' => p.lilac,
  'muted' => p.inkFaint,
  _ => p.indigo,
};

/// The colour of a tone as text on the stage.
Color toneInk(StagePalette p, String tone) => switch (tone) {
  'accent' => p.goldInk,
  'good' => p.mintInk,
  'bad' => p.coralInk,
  'other' => p.lilacInk,
  'muted' => p.inkFaint,
  'main' => p.ink,
  _ => p.inkSoft,
};

/// The fill of a labelled object (a node, a bar): light enough for dark
/// text in both themes.
Color objectFill(StagePalette p, String tone) => switch (tone) {
  'accent' => p.goldLight,
  'main' => p.body,
  'muted' => Color.lerp(p.body, p.bodyShade, .9)!,
  _ => Color.lerp(p.body, toneFill(p, tone), p.isNight ? .42 : .3)!,
};

/// Dark ink for text on an object.
const objectInk = Color(0xFF211F63);

/// Draws marks.
class MarkPainter extends CustomPainter {
  MarkPainter(this.marks, this.p, this.time);
  final List<Mark> marks;
  final StagePalette p;

  /// Ambient seconds, for looping tokens. 0 under reduced motion.
  final double time;

  @override
  void paint(Canvas canvas, Size size) {
    for (final m in marks) {
      if (m.opacity <= .01) continue;
      if (m.opacity < .99) {
        canvas.saveLayer(
          null,
          Paint()..color = Color.fromRGBO(0, 0, 0, m.opacity.clamp(0, 1)),
        );
      }
      _paint(canvas, m);
      if (m.opacity < .99) canvas.restore();
    }
  }

  void _shadow(Canvas canvas, Path path, {double lift = 4}) {
    if (p.dropShadow) {
      canvas.drawPath(
        path.shift(Offset(0, lift)),
        Paint()
          ..color = p.shade
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
    }
  }

  /// A soft pool of shadow (by day) or light (at night) under an object
  /// standing in [r], which grounds it in the scene.
  void _pool(Canvas canvas, Rect r) {
    final center = Offset(r.center.dx, r.bottom + 6);
    final rect = Rect.fromCenter(
      center: center,
      width: r.width * 1.15,
      height: math.max(10, r.height * .22),
    );
    canvas.drawOval(
      rect,
      Paint()
        ..shader = ui.Gradient.radial(center, rect.width / 2, [
          (p.isNight ? const Color(0xFF05041A) : const Color(0xFF3A3070))
              .withValues(alpha: p.isNight ? .45 : .16),
          const Color(0x00000000),
        ]),
    );
  }

  void _glow(Canvas canvas, Path path, Color c, {double strength = 1}) {
    if (p.glow > .5 && strength > 0) {
      canvas.drawPath(
        path,
        Paint()
          ..color = c.withValues(alpha: .35 * strength)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
      );
    }
  }

  void _paint(Canvas canvas, Mark m) {
    final g = m.g;
    final tone = toneFill(p, m.tone);
    switch (m.kind) {
      case MarkKind.box || MarkKind.round:
        final r = Rect.fromCenter(
          center: Offset(g[0], g[1]),
          width: g[2],
          height: g[3],
        );
        final path = Path()
          ..addRRect(
            RRect.fromRectAndRadius(
              r,
              Radius.circular(
                m.kind == MarkKind.round ? r.shortestSide / 2 : g[4],
              ),
            ),
          );
        _pool(canvas, r);
        _shadow(canvas, path);
        _glow(
          canvas,
          path,
          tone,
          strength: m.tone == 'main' || m.tone == 'muted' ? .4 : 1,
        );
        final fill = objectFill(p, m.tone);
        canvas.drawPath(
          path,
          Paint()
            ..shader = ui.Gradient.linear(r.topCenter, r.bottomCenter, [
              Color.lerp(fill, const Color(0xFFFFFFFF), .25)!,
              fill,
            ]),
        );
        // A sheen across the top half, as on a lit glossy object.
        canvas.save();
        canvas.clipPath(path);
        canvas.drawOval(
          Rect.fromLTWH(
            r.left + r.width * .08,
            r.top - r.height * .55,
            r.width * .84,
            r.height,
          ),
          Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: .22),
        );
        canvas.restore();
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = m.tone == 'main' ? p.bodyShade : tone,
        );
      case MarkKind.blob:
        final path = blobPath(Offset(g[0], g[1]), g[2], g[3], m.id.hashCode);
        final c = toneFill(p, m.tone);
        canvas.drawPath(
          path,
          Paint()
            ..shader = ui.Gradient.radial(
              Offset(g[0] - g[2] * .2, g[1] - g[3] * .25),
              math.max(g[2], g[3]) * .75,
              [
                c.withValues(alpha: p.isNight ? .15 : .26),
                c.withValues(alpha: p.isNight ? .06 : .12),
              ],
            ),
        );
        // Granules inside, like cytoplasm, kept faint.
        final rnd = math.Random(m.id.hashCode);
        canvas.save();
        canvas.clipPath(path);
        final n = (g[2] * g[3] / 2600).clamp(6, 60).round();
        for (var i = 0; i < n; i++) {
          final q = Offset(
            g[0] + (rnd.nextDouble() - .5) * g[2] * .9,
            g[1] + (rnd.nextDouble() - .5) * g[3] * .9,
          );
          final drift = math.sin(time * .6 + i) * 2;
          canvas.drawCircle(
            q.translate(drift, 0),
            1.5 + rnd.nextDouble() * 2.5,
            Paint()..color = c.withValues(alpha: p.isNight ? .28 : .3),
          );
        }
        // Light from inside the membrane.
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 18
            ..color = c.withValues(alpha: p.isNight ? .12 : .14)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
        );
        canvas.restore();
        // A double membrane: a soft thick outer band and a crisp inner line.
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 9
            ..color = c.withValues(alpha: p.isNight ? .22 : .25),
        );
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5
            ..color = c.withValues(alpha: .85),
        );
      case MarkKind.atom:
        final (fill, _) = atomColors(m.extra);
        final c = Offset(g[0], g[1]);
        final path = Path()..addOval(Rect.fromCircle(center: c, radius: g[2]));
        _shadow(canvas, path, lift: 3);
        if (m.tone.isNotEmpty) _glow(canvas, path, toneFill(p, m.tone));
        canvas.drawPath(
          path,
          Paint()
            ..shader = ui.Gradient.radial(
              c + Offset(-g[2] * .35, -g[2] * .4),
              g[2] * 1.3,
              [Color.lerp(fill, const Color(0xFFFFFFFF), .45)!, fill],
            ),
        );
        if (m.tone.isNotEmpty) {
          canvas.drawPath(
            path,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..color = toneFill(p, m.tone),
          );
        }
      case MarkKind.subject:
        if (m.data case (final SubjectArt art, final SubjectLook look)) {
          paintSubject(
            canvas,
            art,
            Rect.fromCenter(
              center: Offset(g[0], g[1]),
              width: g[2],
              height: g[3],
            ),
            p,
            look,
            time,
          );
        }
      case MarkKind.prop:
        paintProp(
          canvas,
          m.extra,
          Offset(g[0], g[1]),
          g[2],
          p,
          tone,
          time,
          m.id.hashCode,
        );
      case MarkKind.link:
        _link(canvas, m);
      case MarkKind.token:
        final pos = _tokenAt(m);
        final r = g[7];
        final path = Path()
          ..addRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: pos, width: g[8], height: r * 2),
              Radius.circular(r),
            ),
          );
        _glow(canvas, path, tone, strength: 1.4);
        canvas.drawPath(
          path,
          Paint()
            ..shader = ui.Gradient.linear(
              pos.translate(0, -r),
              pos.translate(0, r),
              [Color.lerp(tone, const Color(0xFFFFFFFF), .35)!, tone],
            ),
        );
      case MarkKind.frame:
        final r = RRect.fromLTRBR(
          g[0],
          g[1],
          g[2],
          g[3],
          const Radius.circular(22),
        );
        canvas.drawRRect(
          r,
          Paint()..color = tone.withValues(alpha: p.isNight ? .10 : .10),
        );
        _dashedRRect(canvas, r, tone.withValues(alpha: .75), 2);
      case MarkKind.poly:
        final pts = [
          for (var i = 0; i + 1 < g.length; i += 2) Offset(g[i], g[i + 1]),
        ];
        if (pts.length < 2) break;
        final path = Path()..moveTo(pts.first.dx, pts.first.dy);
        for (final q in pts.skip(1)) {
          path.lineTo(q.dx, q.dy);
        }
        final closed = m.extra.contains('closed');
        if (closed) path.close();
        if (m.extra.contains('fill')) {
          canvas.drawPath(path, Paint()..color = tone.withValues(alpha: .22));
        }
        final paint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = m.extra.contains('thin') ? 2 : 4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = tone;
        if (!m.extra.contains('dashed')) {
          canvas.drawPath(
            path,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 10
              ..color = tone.withValues(alpha: .18 * p.glow)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
          );
          canvas.drawPath(path, paint);
        } else {
          _dashedPath(canvas, path, paint, 10, 8);
        }
      case MarkKind.dot:
        final c = Offset(g[0], g[1]);
        final path = Path()..addOval(Rect.fromCircle(center: c, radius: g[2]));
        _glow(canvas, path, tone, strength: 1.5);
        _shadow(canvas, path, lift: 2);
        canvas.drawPath(
          path,
          Paint()
            ..shader = ui.Gradient.radial(
              c + Offset(-g[2] * .3, -g[2] * .35),
              g[2] * 1.4,
              [Color.lerp(tone, const Color(0xFFFFFFFF), .5)!, tone],
            ),
        );
      case MarkKind.arrow:
        _arrow(canvas, Offset(g[0], g[1]), Offset(g[2], g[3]), tone, 5);
      case MarkKind.bar:
        final r = RRect.fromLTRBAndCorners(
          g[0],
          g[1],
          g[2],
          g[3],
          topLeft: const Radius.circular(10),
          topRight: const Radius.circular(10),
          bottomLeft: const Radius.circular(3),
          bottomRight: const Radius.circular(3),
        );
        final path = Path()..addRRect(r);
        _pool(canvas, Rect.fromLTRB(g[0], g[3] - 10, g[2], g[3]));
        _shadow(canvas, path);
        _glow(canvas, path, tone, strength: m.tone == 'accent' ? 1 : .4);
        canvas.drawPath(
          path,
          Paint()
            ..shader = ui.Gradient.linear(
              Offset(g[0], g[1]),
              Offset(g[2], g[1]),
              [Color.lerp(tone, const Color(0xFFFFFFFF), .22)!, tone],
            ),
        );
        // A lit cap along the top edge.
        if (g[3] - g[1] > 14) {
          canvas.drawRRect(
            RRect.fromLTRBR(
              g[0] + 4,
              g[1] + 3,
              g[2] - 4,
              g[1] + 9,
              const Radius.circular(4),
            ),
            Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: .3),
          );
        }
      case MarkKind.seg:
        final a = Offset(g[0], g[1]), b = Offset(g[2], g[3]);
        final x = m.extra;
        final c = x.contains('ground')
            ? p.rim
            : x.contains('grid')
            ? p.inkFaint.withValues(alpha: .16)
            : x.contains('axis')
            ? p.inkFaint.withValues(alpha: .7)
            : x.contains('leader')
            ? p.inkFaint.withValues(alpha: .55)
            : tone;
        final w = x.contains('ground')
            ? 4.0
            : x.contains('grid') || x.contains('leader')
            ? 1.2
            : x.contains('axis')
            ? 2.0
            : 3.0;
        final paint = Paint()
          ..strokeWidth = w
          ..strokeCap = StrokeCap.round
          ..color = c;
        if (x.contains('pointer')) {
          canvas.drawLine(
            a,
            b,
            paint
              ..color = p.ink.withValues(alpha: .75)
              ..strokeWidth = 1.8,
          );
          canvas.drawCircle(a, 5.5, Paint()..color = p.body);
          canvas.drawCircle(a, 4, Paint()..color = toneFill(p, m.tone));
        } else if (x.contains('arrow')) {
          _arrow(canvas, a, b, c, w);
        } else if (x.contains('dashed')) {
          _dashedPath(
            canvas,
            Path()
              ..moveTo(a.dx, a.dy)
              ..lineTo(b.dx, b.dy),
            paint..style = PaintingStyle.stroke,
            8,
            7,
          );
        } else {
          canvas.drawLine(a, b, paint);
        }
      case MarkKind.circle:
        final c = Offset(g[0], g[1]);
        final path = Path()..addOval(Rect.fromCircle(center: c, radius: g[2]));
        if (m.extra.contains('fill')) {
          _shadow(canvas, path, lift: 3);
          canvas.drawPath(
            path,
            Paint()
              ..shader = ui.Gradient.radial(
                c + Offset(-g[2] * .3, -g[2] * .35),
                g[2] * 1.4,
                [Color.lerp(tone, const Color(0xFFFFFFFF), .4)!, tone],
              ),
          );
        } else {
          canvas.drawPath(
            path,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..color = tone,
          );
        }
      case MarkKind.rect:
        final r = RRect.fromLTRBR(
          g[0],
          g[1],
          g[0] + g[2],
          g[1] + g[3],
          const Radius.circular(6),
        );
        if (m.extra.contains('fill')) {
          final path = Path()..addRRect(r);
          _shadow(canvas, path);
          canvas.drawRRect(r, Paint()..color = tone);
        } else {
          canvas.drawRRect(
            r,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..color = tone,
          );
        }
      case MarkKind.chip:
        final r = RRect.fromLTRBR(
          g[0],
          g[1],
          g[2],
          g[3],
          Radius.circular((g[3] - g[1]) / 2),
        );
        canvas.drawRRect(
          r,
          Paint()
            ..color = p.isNight
                ? const Color(0xFF26235E)
                : const Color(0xFFFFFFFF),
        );
        canvas.drawRRect(
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = tone.withValues(alpha: .7),
        );
      case MarkKind.panel:
        final r = RRect.fromLTRBR(
          g[0],
          g[1],
          g[2],
          g[3],
          const Radius.circular(18),
        );
        final path = Path()..addRRect(r);
        _shadow(canvas, path);
        canvas.drawRRect(
          r,
          Paint()
            ..color = p.isNight
                ? const Color(0x5A12104A)
                : const Color(0xB8FFFFFF),
        );
        canvas.drawRRect(
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = p.glass.withValues(alpha: p.isNight ? .18 : .7),
        );
      case MarkKind.track:
        final a = Offset(g[0], g[1]), b = Offset(g[2], g[1]);
        canvas.drawLine(
          a,
          b,
          Paint()
            ..strokeWidth = 6
            ..strokeCap = StrokeCap.round
            ..color = p.inkFaint.withValues(alpha: .3),
        );
        final k = Offset(g[3], g[1]);
        canvas.drawLine(
          a,
          k,
          Paint()
            ..strokeWidth = 6
            ..strokeCap = StrokeCap.round
            ..color = p.gold,
        );
        final knob = Path()..addOval(Rect.fromCircle(center: k, radius: 11));
        _shadow(canvas, knob, lift: 2);
        _glow(canvas, knob, p.gold);
        canvas.drawPath(knob, Paint()..color = p.goldLight);
        canvas.drawPath(
          knob,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5
            ..color = p.goldDeep,
        );
    }
  }

  Offset _tokenAt(Mark m) {
    final g = m.g;
    var t = g[6];
    if (t < 0) {
      t = time == 0 ? .5 : ((time * .32 + (m.id.hashCode % 97) / 97) % 1);
    }
    return _quad(Offset(g[0], g[1]), Offset(g[2], g[3]), Offset(g[4], g[5]), t);
  }

  void _link(Canvas canvas, Mark m) {
    final g = m.g;
    final a = Offset(g[0], g[1]),
        c = Offset(g[2], g[3]),
        b = Offset(g[4], g[5]);
    final style = m.extra;
    final color = m.tone == 'muted'
        ? (p.isNight
              ? p.inkFaint.withValues(alpha: .85)
              : p.inkSoft.withValues(alpha: .6))
        : toneFill(p, m.tone);
    final bond = style == 'bond' || style == 'double' || style == 'triple';
    final width = bond ? 6.0 : 4.0;
    Path curve(double shift) {
      final n = _normal(a, b) * shift;
      return Path()
        ..moveTo(a.dx + n.dx, a.dy + n.dy)
        ..quadraticBezierTo(c.dx + n.dx, c.dy + n.dy, b.dx + n.dx, b.dy + n.dy);
    }

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..color = bond
          ? (p.isNight ? p.bodyShade : const Color(0xFF6E6A9A))
          : color;
    final shifts = switch (style) {
      'double' => [-4.5, 4.5],
      'triple' => [-7.0, 0.0, 7.0],
      _ => [0.0],
    };
    for (final s in shifts) {
      final path = curve(s);
      if (style == 'dashed') {
        _dashedPath(canvas, path, paint, 9, 7);
      } else {
        canvas.drawPath(path, paint);
      }
    }
    // Light flowing along an arrow shows its direction without reading it.
    if (style == 'arrow' && m.tone != 'muted') {
      final len = (b - a).distance;
      final n = math.max(1, (len / 90).round());
      for (var i = 0; i < n; i++) {
        final t = ((time * 40 / math.max(len, 1)) + i / n) % 1;
        final q = _quad(a, c, b, .08 + t * .8);
        final fade = math.sin(t * math.pi);
        canvas.drawCircle(
          q,
          3.2,
          Paint()
            ..color = Color.lerp(
              color,
              const Color(0xFFFFFFFF),
              .6,
            )!.withValues(alpha: .75 * fade),
        );
      }
    }
    if (style == 'arrow' || style == 'dashed' || style == 'both') {
      _head(canvas, b, b - _quad(a, c, b, .92), color, 3.5);
    }
    if (style == 'both') _head(canvas, a, a - _quad(a, c, b, .08), color, 3.5);
  }

  void _arrow(Canvas canvas, Offset a, Offset b, Color c, double w) {
    final d = b - a;
    if (d.distance < 1) return;
    final u = d / d.distance;
    final end = b - u * (w * 2.2);
    canvas.drawLine(
      a,
      end,
      Paint()
        ..strokeWidth = w
        ..strokeCap = StrokeCap.round
        ..color = c,
    );
    _head(canvas, b, d, c, w);
  }

  void _head(Canvas canvas, Offset tip, Offset dir, Color c, double w) {
    if (dir.distance == 0) return;
    final u = dir / dir.distance;
    final n = Offset(-u.dy, u.dx);
    final len = 9 + w * 2.2, half = 5 + w;
    final path = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(
        tip.dx - u.dx * len + n.dx * half,
        tip.dy - u.dy * len + n.dy * half,
      )
      ..lineTo(tip.dx - u.dx * len * .72, tip.dy - u.dy * len * .72)
      ..lineTo(
        tip.dx - u.dx * len - n.dx * half,
        tip.dy - u.dy * len - n.dy * half,
      )
      ..close();
    canvas.drawPath(path, Paint()..color = c);
  }

  void _dashedPath(
    Canvas canvas,
    Path path,
    Paint paint,
    double on,
    double off,
  ) {
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(
          metric.extractPath(d, math.min(d + on, metric.length)),
          paint,
        );
        d += on + off;
      }
    }
  }

  void _dashedRRect(Canvas canvas, RRect r, Color c, double w) => _dashedPath(
    canvas,
    Path()..addRRect(r),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..color = c,
    10,
    7,
  );

  @override
  bool shouldRepaint(MarkPainter old) => true;
}

Offset _quad(Offset a, Offset c, Offset b, double t) {
  final u = 1 - t;
  return a * (u * u) + c * (2 * u * t) + b * (t * t);
}

/// A point on the link mark's curve, t from 0 to 1.
Offset linkPoint(List<double> g, double t) =>
    _quad(Offset(g[0], g[1]), Offset(g[2], g[3]), Offset(g[4], g[5]), t);

Offset _normal(Offset a, Offset b) {
  final d = b - a;
  if (d.distance == 0) return Offset.zero;
  return Offset(-d.dy, d.dx) / d.distance;
}

/// A soft organic outline around ([w] by [h]) at [c]; the same [seed]
/// gives the same wobble, so a blob keeps its shape between steps.
Path blobPath(Offset c, double w, double h, int seed) {
  final rnd = math.Random(seed);
  final k = [for (var i = 0; i < 3; i++) rnd.nextDouble() * math.pi * 2];
  const n = 48;
  final pts = <Offset>[];
  for (var i = 0; i < n; i++) {
    final a = i / n * math.pi * 2;
    final wob =
        1 +
        .035 * math.sin(3 * a + k[0]) +
        .025 * math.sin(5 * a + k[1]) +
        .02 * math.sin(2 * a + k[2]);
    pts.add(c + Offset(math.cos(a) * w / 2 * wob, math.sin(a) * h / 2 * wob));
  }
  final path = Path()
    ..moveTo((pts[0].dx + pts[1].dx) / 2, (pts[0].dy + pts[1].dy) / 2);
  for (var i = 1; i <= n; i++) {
    final p0 = pts[i % n], p1 = pts[(i + 1) % n];
    path.quadraticBezierTo(
      p0.dx,
      p0.dy,
      (p0.dx + p1.dx) / 2,
      (p0.dy + p1.dy) / 2,
    );
  }
  return path..close();
}

/// Fill and symbol ink of an element, in the usual chemistry colours softened
/// to the stage.
(Color, Color) atomColors(String element) => switch (element) {
  'H' => (const Color(0xFFF4F3FF), objectInk),
  'C' => (const Color(0xFF4A4766), const Color(0xFFFFFFFF)),
  'O' => (const Color(0xFFFF6B5A), const Color(0xFF3A0B05)),
  'N' => (const Color(0xFF6C7CFF), const Color(0xFF0B0F3A)),
  'S' => (const Color(0xFFFFD34D), objectInk),
  'P' => (const Color(0xFFFF9F43), objectInk),
  'Cl' || 'F' => (const Color(0xFF4FD69C), const Color(0xFF05301F)),
  'Na' || 'K' || 'Li' => (const Color(0xFFB79CFF), objectInk),
  'Fe' || 'Cu' || 'Zn' || 'Mg' || 'Ca' => (const Color(0xFFC9C4D9), objectInk),
  _ => (const Color(0xFFE2A8FF), objectInk),
};

/// The radius an atom is drawn at.
double atomRadius(String element) => element == 'H' ? 17 : 23;
