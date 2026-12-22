import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../stage/palette.dart';

/// Illustrated subjects for common teaching topics, drawn large enough to be
/// the hero of a scene. Width and height per unit of size, as in [propSize].
const richPropBoxes = <String, (double, double)>{
  'cell': (1.55, 1.1),
  'nucleus': (1.0, 1.0),
  'mitochondrion': (1.7, .9),
  'golgi': (1.3, .95),
  'lungs': (1.35, 1.15),
  'brain': (1.35, 1.0),
  'heart': (1.0, 1.15),
  'flame': (.75, 1.1),
  'beaker': (.85, 1.05),
  'cannon': (1.6, 1.0),
  'speaker': (.95, 1.15),
  'piano': (1.8, .8),
  'resistor': (1.5, .5),
  'switch': (1.4, .6),
  'globe': (1.0, 1.0),
  'planet': (1.5, 1.0),
  'rocket': (.7, 1.35),
  'fish': (1.4, .8),
  'camel': (1.45, 1.15),
  'castle': (1.5, 1.15),
  'book': (1.4, .9),
  'scroll': (1.4, .9),
  'stall': (1.35, 1.15),
  'train': (1.9, .8),
  'terminal': (1.45, 1.0),
  'chip': (1.0, 1.0),
};

/// Props of [richPropBoxes] that float rather than stand on the ground.
const richFloating = {
  'cell',
  'nucleus',
  'mitochondrion',
  'golgi',
  'lungs',
  'brain',
  'heart',
  'globe',
  'planet',
  'rocket',
  'fish',
  'chip',
};

/// Draws the rich prop [kind] in [box]; false when [kind] is not one.
bool paintRichProp(
  Canvas canvas,
  String kind,
  Rect box,
  double s,
  StagePalette p,
  Color tone,
  double time,
  int seed,
) {
  if (!richPropBoxes.containsKey(kind)) return false;
  final l = box.left, t = box.top, w = box.width, h = box.height;
  final c = box.center;
  final night = p.isNight;
  final white = const Color(0xFFFFFFFF);
  Color lift(Color x, double k) => Color.lerp(x, white, k)!;
  Color sink(Color x, double k) => Color.lerp(x, const Color(0xFF1A1450), k)!;
  // More than two colours need stops; spread them evenly unless given.
  List<double>? even(List<Color> cs) => cs.length <= 2
      ? null
      : [for (var i = 0; i < cs.length; i++) i / (cs.length - 1)];
  Paint lin(Rect r, List<Color> cs) => Paint()
    ..shader = ui.Gradient.linear(r.topCenter, r.bottomCenter, cs, even(cs));
  Paint rad(Offset at, double r, List<Color> cs, [List<double>? stops]) =>
      Paint()..shader = ui.Gradient.radial(at, r, cs, stops ?? even(cs));
  Paint line(Color col, double width) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = col;
  void glow(Path path, Color col, [double k = 1]) {
    if (p.glow > .5) {
      canvas.drawPath(
        path,
        Paint()
          ..color = col.withValues(alpha: .38 * k)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
      );
    }
  }

  void sphere(Offset at, double r, Color col, {double sheen = .5}) {
    final path = Path()..addOval(Rect.fromCircle(center: at, radius: r));
    canvas.drawPath(
      path,
      rad(
        at - Offset(r * .35, r * .4),
        r * 1.45,
        [lift(col, sheen), col, sink(col, .35)],
        const [0, .55, 1],
      ),
    );
  }

  Path wobbly(Offset at, double rx, double ry, int k, double amt) {
    final path = Path();
    for (var i = 0; i <= 48; i++) {
      final a = i / 48 * math.pi * 2;
      final f =
          1 +
          amt * math.sin(a * k + seed % 7) +
          amt * .5 * math.sin(a * (k + 2));
      final q = at + Offset(math.cos(a) * rx * f, math.sin(a) * ry * f);
      i == 0 ? path.moveTo(q.dx, q.dy) : path.lineTo(q.dx, q.dy);
    }
    return path..close();
  }

  final rnd = math.Random(seed);
  switch (kind) {
    case 'cell':
      final membrane = wobbly(c, w * .48, h * .46, 3, .035);
      glow(membrane, tone, .7);
      canvas.drawPath(
        membrane,
        rad(c - Offset(w * .12, h * .15), w * .6, [
          lift(tone, night ? .55 : .75).withValues(alpha: night ? .55 : .8),
          tone.withValues(alpha: night ? .35 : .45),
        ]),
      );
      canvas.save();
      canvas.clipPath(membrane);
      // Endoplasmic reticulum folds around the nucleus.
      for (var k = 0; k < 3; k++) {
        final r = w * (.2 + k * .045);
        canvas.drawArc(
          Rect.fromCircle(center: c + Offset(-w * .08, 0), radius: r),
          .4 + k * .2,
          2.2,
          false,
          line(sink(tone, .2).withValues(alpha: .5), 3),
        );
      }
      // Mitochondria and vesicles.
      for (var i = 0; i < 4; i++) {
        final a = i * 1.7 + .6;
        final at = c + Offset(math.cos(a) * w * .33, math.sin(a) * h * .3);
        canvas.save();
        canvas.translate(at.dx, at.dy);
        canvas.rotate(a);
        final m = Rect.fromCenter(
          center: Offset.zero,
          width: w * .14,
          height: h * .08,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(m, Radius.circular(h * .04)),
          Paint()
            ..color = night ? const Color(0xFFFF9F7A) : const Color(0xFFF08A6A),
        );
        canvas.drawPath(
          Path()
            ..moveTo(m.left + 4, 0)
            ..relativeLineTo(m.width * .2, -m.height * .25)
            ..relativeLineTo(m.width * .2, m.height * .5)
            ..relativeLineTo(m.width * .2, -m.height * .5)
            ..relativeLineTo(m.width * .2, m.height * .25),
          line(const Color(0xFFFFE0D2), 1.6),
        );
        canvas.restore();
      }
      for (var i = 0; i < 9; i++) {
        final at =
            c +
            Offset(
              (rnd.nextDouble() - .5) * w * .8,
              (rnd.nextDouble() - .5) * h * .75,
            );
        if ((at - c).distance < w * .2) continue;
        sphere(
          at,
          s * .035,
          night ? const Color(0xFFB9A4FF) : const Color(0xFF9C86F0),
        );
      }
      canvas.restore();
      // The nucleus, off centre.
      final nc = c + Offset(-w * .08, -h * .02);
      sphere(
        nc,
        w * .16,
        night ? const Color(0xFF7D6BE8) : const Color(0xFF8F7FF0),
        sheen: .45,
      );
      sphere(
        nc + Offset(w * .04, h * .02),
        w * .05,
        night ? const Color(0xFF4A3BB8) : const Color(0xFF5E4FCB),
      );
      canvas.drawPath(membrane, line(lift(tone, .2), s * .03));
      canvas.drawPath(membrane, line(tone.withValues(alpha: .35), s * .08));
    case 'nucleus':
      final r = w * .48;
      final env = Path()..addOval(Rect.fromCircle(center: c, radius: r));
      glow(env, tone, .8);
      sphere(c, r, lift(tone, night ? .1 : .25), sheen: .4);
      // Chromatin threads.
      for (var i = 0; i < 6; i++) {
        final a = i * 1.1;
        final path = Path()
          ..moveTo(c.dx + math.cos(a) * r * .6, c.dy + math.sin(a) * r * .6);
        path.quadraticBezierTo(
          c.dx + math.cos(a + 1) * r * .2,
          c.dy + math.sin(a + 1) * r * .2,
          c.dx + math.cos(a + 2) * r * .55,
          c.dy + math.sin(a + 2) * r * .55,
        );
        canvas.drawPath(path, line(sink(tone, .3).withValues(alpha: .55), 2.5));
      }
      sphere(c + Offset(r * .2, r * .15), r * .28, sink(tone, .45));
      // Pores on the envelope.
      for (var i = 0; i < 10; i++) {
        final a = i / 10 * math.pi * 2;
        canvas.drawCircle(
          c + Offset(math.cos(a), math.sin(a)) * r * .97,
          2.6,
          Paint()..color = sink(tone, .5),
        );
      }
    case 'mitochondrion':
      final outer = RRect.fromRectAndRadius(box, Radius.circular(h * .5));
      final path = Path()..addRRect(outer);
      glow(path, tone, .8);
      canvas.drawRRect(outer, lin(box, [lift(tone, .45), tone]));
      final inner = outer.deflate(s * .07);
      canvas.drawRRect(inner, lin(box, [lift(tone, .7), lift(tone, .35)]));
      // The folded inner membrane (cristae).
      final cr = Path()
        ..moveTo(inner.left + inner.width * .08, inner.center.dy);
      const folds = 6;
      for (var i = 0; i < folds; i++) {
        final x0 = inner.left + inner.width * (.1 + i * .8 / folds);
        final x1 = x0 + inner.width * .8 / folds;
        final up = i.isEven;
        final y = up
            ? inner.top + inner.height * .12
            : inner.bottom - inner.height * .12;
        cr.cubicTo(x0, y, x1, y, x1, inner.center.dy);
      }
      canvas.drawPath(cr, line(sink(tone, .15), s * .045));
      canvas.drawRRect(outer, line(sink(tone, .2), 2));
    case 'golgi':
      for (var i = 0; i < 5; i++) {
        final y = t + h * (.18 + i * .16);
        final arc = Path()
          ..moveTo(l + w * .1, y + h * .07)
          ..quadraticBezierTo(c.dx, y - h * .14, l + w * .9, y + h * .07)
          ..quadraticBezierTo(c.dx, y + h * .03, l + w * .1, y + h * .07);
        if (i == 2) glow(arc, tone, .6);
        canvas.drawPath(
          arc,
          lin(box, [lift(tone, .45), lift(tone, .1 + i * .06)]),
        );
        canvas.drawPath(arc, line(sink(tone, .25), 1.5));
      }
      for (final q in [
        Offset(l + w * .05, t + h * .3),
        Offset(l + w * .96, t + h * .55),
        Offset(l + w * .9, t + h * .85),
      ]) {
        sphere(q, s * .06, lift(tone, .2));
      }
    case 'lungs':
      final col = night ? const Color(0xFFFF9FB0) : const Color(0xFFF2849A);
      final trachea = Rect.fromLTWH(c.dx - w * .05, t, w * .1, h * .4);
      canvas.drawRRect(
        RRect.fromRectAndRadius(trachea, Radius.circular(w * .05)),
        lin(trachea, [const Color(0xFFE9E4FF), const Color(0xFFC9C2F0)]),
      );
      for (final side in [-1.0, 1.0]) {
        final lobe = Path()
          ..moveTo(c.dx + side * w * .06, t + h * .3)
          ..cubicTo(
            c.dx + side * w * .5,
            t + h * .05,
            c.dx + side * w * .55,
            t + h * .95,
            c.dx + side * w * .3,
            t + h * .98,
          )
          ..cubicTo(
            c.dx + side * w * .12,
            t + h,
            c.dx + side * w * .05,
            t + h * .8,
            c.dx + side * w * .06,
            t + h * .3,
          )
          ..close();
        glow(lobe, col, .5);
        canvas.drawPath(
          lobe,
          rad(Offset(c.dx + side * w * .2, t + h * .4), w * .45, [
            lift(col, .35),
            col,
            sink(col, .2),
          ]),
        );
        // Bronchi branching into the lobe.
        final b = line(
          const Color(0xFFE9E4FF).withValues(alpha: .85),
          s * .035,
        );
        final root = Offset(c.dx, t + h * .38);
        final mid = Offset(c.dx + side * w * .18, t + h * .5);
        canvas.drawLine(root, mid, b);
        for (final (dx, dy) in [(.32, .42), (.3, .65), (.2, .78)]) {
          canvas.drawLine(
            mid,
            Offset(c.dx + side * w * dx, t + h * dy),
            line(b.color, s * .02),
          );
        }
      }
    case 'brain':
      final col = night ? const Color(0xFFF2A9C9) : const Color(0xFFEE9DBF);
      final outline = wobbly(c, w * .48, h * .45, 9, .03);
      glow(outline, col, .5);
      canvas.drawPath(
        outline,
        rad(c - Offset(w * .15, h * .2), w * .6, [
          lift(col, .35),
          col,
          sink(col, .15),
        ]),
      );
      canvas.save();
      canvas.clipPath(outline);
      final fold = line(sink(col, .3).withValues(alpha: .65), s * .025);
      for (var i = 0; i < 9; i++) {
        final y = t + h * (.12 + i * .1);
        final path = Path()..moveTo(l, y);
        for (var x = l; x <= l + w; x += w / 10) {
          path.quadraticBezierTo(
            x + w / 20,
            y + (rnd.nextDouble() - .5) * h * .14,
            x + w / 10,
            y + (rnd.nextDouble() - .5) * h * .05,
          );
        }
        canvas.drawPath(path, fold);
      }
      canvas.restore();
      canvas.drawLine(
        Offset(c.dx, t + h * .1),
        Offset(c.dx, t + h * .85),
        line(sink(col, .35), s * .03),
      );
    case 'heart':
      final col = p.coral;
      final beat = 1 + .035 * math.max(0, math.sin(time * 5));
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.scale(beat);
      canvas.translate(-c.dx, -c.dy);
      // The great vessels on top.
      final vessel = line(
        night ? const Color(0xFF8FA8FF) : const Color(0xFF6E86E8),
        s * .1,
      );
      canvas.drawLine(
        Offset(l + w * .32, t + h * .3),
        Offset(l + w * .3, t + h * .04),
        vessel,
      );
      // The aorta rises from the middle and arches over to the right.
      final aorta = Path()
        ..moveTo(l + w * .55, t + h * .3)
        ..cubicTo(
          l + w * .52,
          t - h * .02,
          l + w * .9,
          t - h * .04,
          l + w * .95,
          t + h * .26,
        );
      canvas.drawPath(aorta, line(lift(col, .1), s * .13));
      canvas.drawPath(
        aorta,
        line(lift(col, .45).withValues(alpha: .5), s * .04),
      );
      final body = Path()
        ..moveTo(l + w * .5, t + h * .25)
        ..cubicTo(
          l + w * .05,
          t + h * .12,
          l - w * .02,
          t + h * .6,
          l + w * .42,
          t + h * .98,
        )
        ..cubicTo(
          l + w * .7,
          t + h * .82,
          l + w * 1.02,
          t + h * .55,
          l + w * .86,
          t + h * .3,
        )
        ..cubicTo(
          l + w * .78,
          t + h * .18,
          l + w * .62,
          t + h * .2,
          l + w * .5,
          t + h * .25,
        )
        ..close();
      glow(body, col, .7);
      canvas.drawPath(
        body,
        rad(Offset(l + w * .38, t + h * .4), w * .7, [
          lift(col, .4),
          col,
          sink(col, .25),
        ]),
      );
      // The groove between the chambers.
      canvas.drawPath(
        Path()
          ..moveTo(l + w * .6, t + h * .3)
          ..quadraticBezierTo(l + w * .5, t + h * .6, l + w * .44, t + h * .94),
        line(sink(col, .35).withValues(alpha: .6), s * .025),
      );
      canvas.restore();
    case 'flame':
      final flick = math.sin(time * 9 + seed) * .04;
      Path tongue(double k) => Path()
        ..moveTo(c.dx, t + h * (.02 + (1 - k) * .3 + flick))
        ..cubicTo(
          c.dx + w * .55 * k,
          t + h * .45,
          c.dx + w * .5 * k,
          t + h * .98,
          c.dx,
          t + h * .98,
        )
        ..cubicTo(
          c.dx - w * .5 * k,
          t + h * .98,
          c.dx - w * .55 * k,
          t + h * .45,
          c.dx,
          t + h * (.02 + (1 - k) * .3 + flick),
        )
        ..close();
      final outer = tongue(1);
      glow(outer, const Color(0xFFFF8A3D), 1.2);
      canvas.drawPath(
        outer,
        lin(box, [const Color(0xFFFF7A3D), const Color(0xFFFFB13D)]),
      );
      canvas.drawPath(
        tongue(.62),
        lin(box, [const Color(0xFFFFC94D), const Color(0xFFFFE07A)]),
      );
      canvas.drawPath(tongue(.3), Paint()..color = const Color(0xFFFFF6D6));
    case 'beaker':
      final glass = Path()
        ..moveTo(l + w * .08, t)
        ..lineTo(l + w * .16, t + h * .08)
        ..lineTo(l + w * .16, t + h * .92)
        ..quadraticBezierTo(l + w * .16, t + h, l + w * .26, t + h)
        ..lineTo(l + w * .82, t + h)
        ..quadraticBezierTo(l + w * .92, t + h, l + w * .92, t + h * .92)
        ..lineTo(l + w * .92, t + h * .06)
        ..lineTo(l + w * .96, t);
      final level = t + h * .42 + math.sin(time * 1.5) * 2;
      final liquid = Rect.fromLTRB(l + w * .16, level, l + w * .92, t + h);
      canvas.save();
      canvas.clipPath(
        Path()
          ..addRRect(RRect.fromRectAndRadius(liquid, Radius.circular(w * .08))),
      );
      glow(Path()..addRect(liquid), tone, .6);
      canvas.drawRect(liquid, lin(liquid, [lift(tone, .3), tone]));
      for (var i = 0; i < 5; i++) {
        final y = t + h - ((time * 22 + i * 37) % (t + h - level));
        canvas.drawCircle(
          Offset(l + w * (.3 + i * .12), y),
          3,
          Paint()..color = white.withValues(alpha: .55),
        );
      }
      canvas.restore();
      canvas.drawPath(
        glass,
        Paint()..color = white.withValues(alpha: night ? .1 : .25),
      );
      canvas.drawPath(
        glass,
        line(
          night ? const Color(0xFFD9D6FF) : const Color(0xFF7C78C8),
          s * .035,
        ),
      );
      for (var i = 1; i < 4; i++) {
        final y = t + h * (.3 + i * .15);
        canvas.drawLine(
          Offset(l + w * .16, y),
          Offset(l + w * .32, y),
          line(night ? const Color(0xFFD9D6FF) : const Color(0xFF7C78C8), 2),
        );
      }
    case 'cannon':
      final metal = night ? const Color(0xFFB9B4FF) : const Color(0xFF6E68C8);
      canvas.save();
      canvas.translate(l + w * .38, t + h * .58);
      canvas.rotate(-.55);
      final barrel = RRect.fromLTRBR(
        -w * .1,
        -h * .14,
        w * .6,
        h * .14,
        Radius.circular(h * .12),
      );
      glow(Path()..addRRect(barrel), metal, .4);
      canvas.drawRRect(
        barrel,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(0, -h * .14),
            Offset(0, h * .14),
            [lift(metal, .45), metal, sink(metal, .3)],
            const [0, .5, 1],
          ),
      );
      canvas.drawRRect(
        RRect.fromLTRBR(
          w * .52,
          -h * .17,
          w * .62,
          h * .17,
          Radius.circular(4),
        ),
        Paint()..color = sink(metal, .15),
      );
      canvas.restore();
      final wood = night ? const Color(0xFFB98A5E) : const Color(0xFF9C6B45);
      canvas.drawRRect(
        RRect.fromLTRBR(
          l + w * .12,
          t + h * .62,
          l + w * .66,
          t + h * .8,
          Radius.circular(6),
        ),
        lin(box, [lift(wood, .2), wood]),
      );
      for (final x in [.24, .54]) {
        final wc = Offset(l + w * x, t + h * .8);
        canvas.drawCircle(wc, h * .18, Paint()..color = sink(wood, .2));
        canvas.drawCircle(wc, h * .18, line(lift(wood, .3), 3));
        for (var k = 0; k < 4; k++) {
          final a = k * math.pi / 4;
          canvas.drawLine(
            wc + Offset(math.cos(a), math.sin(a)) * h * .16,
            wc - Offset(math.cos(a), math.sin(a)) * h * .16,
            line(lift(wood, .2), 2),
          );
        }
      }
    case 'speaker':
      final b = RRect.fromRectAndRadius(
        Rect.fromLTWH(l, t, w * .8, h),
        Radius.circular(s * .1),
      );
      canvas.drawRRect(b, lin(b.outerRect, [p.body, p.bodyShade]));
      final cone = Offset(l + w * .4, t + h * .62);
      final pulse = 1 + .05 * math.sin(time * 12);
      canvas.drawCircle(
        cone,
        w * .27 * pulse,
        rad(cone, w * .3, [lift(tone, .3), tone, sink(tone, .4)]),
      );
      canvas.drawCircle(cone, w * .08, Paint()..color = sink(tone, .45));
      canvas.drawCircle(
        Offset(l + w * .4, t + h * .2),
        w * .1,
        rad(Offset(l + w * .4, t + h * .2), w * .1, [
          lift(tone, .3),
          sink(tone, .3),
        ]),
      );
      for (var i = 0; i < 3; i++) {
        final k = ((time * .8 + i / 3) % 1);
        canvas.drawArc(
          Rect.fromCircle(center: cone, radius: w * (.35 + k * .45)),
          -.6,
          1.2,
          false,
          line(tone.withValues(alpha: (1 - k) * .8), 3),
        );
      }
    case 'piano':
      final frame = RRect.fromRectAndRadius(box, Radius.circular(s * .06));
      canvas.drawRRect(
        frame,
        lin(box, [sink(p.indigo, .1), sink(p.indigo, .5)]),
      );
      final keys = Rect.fromLTRB(
        l + w * .04,
        t + h * .22,
        l + w * .96,
        t + h * .92,
      );
      const n = 14;
      final kw = keys.width / n;
      for (var i = 0; i < n; i++) {
        final k = RRect.fromLTRBAndCorners(
          keys.left + i * kw + 1,
          keys.top,
          keys.left + (i + 1) * kw - 1,
          keys.bottom,
          bottomLeft: const Radius.circular(4),
          bottomRight: const Radius.circular(4),
        );
        canvas.drawRRect(
          k,
          lin(k.outerRect, [const Color(0xFFFFFFFF), const Color(0xFFE6E3F5)]),
        );
      }
      for (var i = 0; i < n - 1; i++) {
        if (i % 7 == 2 || i % 7 == 6) continue;
        final x = keys.left + (i + 1) * kw;
        canvas.drawRRect(
          RRect.fromLTRBR(
            x - kw * .3,
            keys.top,
            x + kw * .3,
            keys.top + keys.height * .6,
            const Radius.circular(3),
          ),
          Paint()..color = const Color(0xFF1F1B4A),
        );
      }
    case 'resistor':
      canvas.drawLine(
        Offset(l, c.dy),
        Offset(l + w * .2, c.dy),
        line(
          night ? const Color(0xFFD9D6FF) : const Color(0xFF6E6A9A),
          s * .05,
        ),
      );
      canvas.drawLine(
        Offset(l + w * .8, c.dy),
        Offset(l + w, c.dy),
        line(
          night ? const Color(0xFFD9D6FF) : const Color(0xFF6E6A9A),
          s * .05,
        ),
      );
      final bodyR = RRect.fromLTRBR(
        l + w * .18,
        t + h * .12,
        l + w * .82,
        t + h * .88,
        Radius.circular(h * .3),
      );
      canvas.drawRRect(
        bodyR,
        lin(bodyR.outerRect, [
          const Color(0xFFF2D7A8),
          const Color(0xFFD9B27A),
        ]),
      );
      for (final (x, col) in [
        (.3, const Color(0xFF8C4A2F)),
        (.42, const Color(0xFF1F1B4A)),
        (.54, const Color(0xFFE0524A)),
        (.7, const Color(0xFFD9A93D)),
      ]) {
        canvas.drawRect(
          Rect.fromLTWH(l + w * x, t + h * .12, w * .05, h * .76),
          Paint()..color = col,
        );
      }
    case 'switch':
      final ink = night ? const Color(0xFFD9D6FF) : const Color(0xFF6E6A9A);
      final a = Offset(l + w * .15, t + h * .7),
          b = Offset(l + w * .85, t + h * .7);
      canvas.drawLine(Offset(l, a.dy), a, line(ink, s * .05));
      canvas.drawLine(b, Offset(l + w, b.dy), line(ink, s * .05));
      final open = tone != p.mint;
      final tip = open ? Offset(l + w * .78, t + h * .1) : b;
      canvas.drawLine(a, tip, line(tone, s * .07));
      canvas.drawCircle(a, s * .06, Paint()..color = ink);
      canvas.drawCircle(b, s * .06, Paint()..color = ink);
    case 'globe':
      final r = w * .48;
      final ocean = night ? const Color(0xFF3D7BE0) : const Color(0xFF5FA8F0);
      final g = Path()..addOval(Rect.fromCircle(center: c, radius: r));
      glow(g, ocean, .8);
      sphere(c, r, ocean, sheen: .35);
      canvas.save();
      canvas.clipPath(g);
      final land = night ? const Color(0xFF4FC79A) : const Color(0xFF5CC98F);
      final spin = (time * 6) % (r * 4);
      for (var i = 0; i < 5; i++) {
        final x = l + ((i * r * .8 + spin) % (r * 4)) - r;
        final y = c.dy + (i.isEven ? -1 : 1) * r * (.15 + .1 * i);
        canvas.drawPath(
          wobbly(Offset(x, y), r * .32, r * .2, 3 + i, .2),
          Paint()..color = land,
        );
      }
      canvas.restore();
      canvas.drawOval(
        Rect.fromCircle(center: c, radius: r),
        line(white.withValues(alpha: .25), 2),
      );
    case 'planet':
      final r = h * .4;
      final col = tone;
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(-.3);
      final back = Rect.fromCenter(
        center: Offset.zero,
        width: w * .98,
        height: h * .3,
      );
      canvas.drawArc(
        back,
        math.pi,
        math.pi,
        false,
        line(lift(col, .4).withValues(alpha: .7), s * .05),
      );
      canvas.restore();
      glow(Path()..addOval(Rect.fromCircle(center: c, radius: r)), col, .9);
      sphere(c, r, col, sheen: .4);
      for (var i = 0; i < 3; i++) {
        canvas.drawArc(
          Rect.fromCircle(center: c, radius: r),
          .2 + i * .35,
          .5,
          false,
          line(sink(col, .2).withValues(alpha: .4), 4),
        );
      }
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(-.3);
      canvas.drawArc(back, 0, math.pi, false, line(lift(col, .4), s * .05));
      canvas.restore();
    case 'rocket':
      final hull = Path()
        ..moveTo(c.dx, t)
        ..cubicTo(
          c.dx + w * .4,
          t + h * .2,
          c.dx + w * .32,
          t + h * .6,
          c.dx + w * .24,
          t + h * .78,
        )
        ..lineTo(c.dx - w * .24, t + h * .78)
        ..cubicTo(
          c.dx - w * .32,
          t + h * .6,
          c.dx - w * .4,
          t + h * .2,
          c.dx,
          t,
        )
        ..close();
      final flameH = h * (.16 + .04 * math.sin(time * 14));
      final fl = Path()
        ..moveTo(c.dx - w * .16, t + h * .78)
        ..quadraticBezierTo(
          c.dx,
          t + h * .78 + flameH * 1.6,
          c.dx + w * .16,
          t + h * .78,
        )
        ..close();
      glow(fl, const Color(0xFFFF9A3D), 1.4);
      canvas.drawPath(
        fl,
        lin(Rect.fromLTWH(l, t + h * .78, w, flameH), [
          const Color(0xFFFFE07A),
          const Color(0xFFFF7A3D),
        ]),
      );
      for (final side in [-1.0, 1.0]) {
        canvas.drawPath(
          Path()
            ..moveTo(c.dx + side * w * .22, t + h * .55)
            ..lineTo(c.dx + side * w * .5, t + h * .85)
            ..lineTo(c.dx + side * w * .2, t + h * .78)
            ..close(),
          Paint()..color = tone,
        );
      }
      canvas.drawPath(
        hull,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(l, 0),
            Offset(l + w, 0),
            [
              const Color(0xFFFFFFFF),
              const Color(0xFFD9D6F5),
              const Color(0xFFA9A3E0),
            ],
            const [0, .5, 1],
          ),
      );
      canvas.drawCircle(
        Offset(c.dx, t + h * .35),
        w * .12,
        Paint()..color = p.screen,
      );
      canvas.drawCircle(Offset(c.dx, t + h * .35), w * .12, line(tone, 3));
    case 'fish':
      final bob = math.sin(time * 2 + seed) * 3;
      final bodyP = Path()
        ..moveTo(l + w * .12, c.dy + bob)
        ..quadraticBezierTo(
          l + w * .4,
          t - h * .1 + bob,
          l + w * .78,
          c.dy + bob,
        )
        ..quadraticBezierTo(
          l + w * .4,
          t + h * 1.1 + bob,
          l + w * .12,
          c.dy + bob,
        )
        ..close();
      final tail = Path()
        ..moveTo(l + w * .74, c.dy + bob)
        ..lineTo(l + w, t + h * .15 + bob)
        ..lineTo(l + w * .94, c.dy + bob)
        ..lineTo(l + w, t + h * .85 + bob)
        ..close();
      glow(bodyP, tone, .6);
      canvas.drawPath(tail, Paint()..color = sink(tone, .1));
      canvas.drawPath(bodyP, lin(box, [lift(tone, .4), tone]));
      canvas.drawCircle(
        Offset(l + w * .26, c.dy - h * .08 + bob),
        s * .05,
        Paint()..color = const Color(0xFF1F1B4A),
      );
      canvas.drawCircle(
        Offset(l + w * .25, c.dy - h * .1 + bob),
        s * .015,
        Paint()..color = white,
      );
    case 'camel':
      final fur = night ? const Color(0xFFE8B97A) : const Color(0xFFD9A05E);
      final legs = line(sink(fur, .15), s * .07);
      for (final x in [.3, .4, .66, .76]) {
        canvas.drawLine(
          Offset(l + w * x, t + h * .62),
          Offset(l + w * x, t + h),
          legs,
        );
      }
      final bodyP = Path()
        ..moveTo(l + w * .22, t + h * .66)
        ..quadraticBezierTo(l + w * .28, t + h * .2, l + w * .42, t + h * .42)
        ..quadraticBezierTo(l + w * .52, t + h * .15, l + w * .66, t + h * .42)
        ..quadraticBezierTo(l + w * .82, t + h * .4, l + w * .84, t + h * .66)
        ..close();
      canvas.drawPath(bodyP, lin(box, [lift(fur, .25), fur]));
      final neck = Path()
        ..moveTo(l + w * .8, t + h * .5)
        ..quadraticBezierTo(l + w * .92, t + h * .4, l + w * .9, t + h * .18)
        ..lineTo(l + w * 1.0, t + h * .16)
        ..quadraticBezierTo(l + w * 1.0, t + h * .1, l + w * .92, t + h * .08)
        ..quadraticBezierTo(l + w * .82, t + h * .1, l + w * .84, t + h * .3)
        ..quadraticBezierTo(l + w * .84, t + h * .42, l + w * .74, t + h * .48)
        ..close();
      canvas.drawPath(neck, Paint()..color = fur);
      canvas.drawCircle(
        Offset(l + w * .93, t + h * .12),
        s * .018,
        Paint()..color = const Color(0xFF1F1B4A),
      );
      canvas.drawRRect(
        RRect.fromLTRBR(
          l + w * .38,
          t + h * .3,
          l + w * .6,
          t + h * .44,
          const Radius.circular(6),
        ),
        Paint()..color = tone,
      );
    case 'castle':
      final stone = night ? const Color(0xFFC9C2F0) : const Color(0xFFB4ADE0);
      Rect tower(double x, double tw, double th) =>
          Rect.fromLTWH(l + w * x, t + h * (1 - th), w * tw, h * th);
      for (final r in [
        tower(.0, .22, .85),
        tower(.78, .22, .85),
        tower(.18, .64, .6),
      ]) {
        canvas.drawRect(r, lin(r, [lift(stone, .25), stone]));
        for (var x = r.left; x < r.right - 4; x += r.width / 4) {
          canvas.drawRect(
            Rect.fromLTWH(x, r.top - h * .07, r.width / 8, h * .07),
            Paint()..color = lift(stone, .15),
          );
        }
      }
      final gate = Path()
        ..moveTo(c.dx - w * .1, t + h)
        ..lineTo(c.dx - w * .1, t + h * .72)
        ..arcToPoint(
          Offset(c.dx + w * .1, t + h * .72),
          radius: Radius.circular(w * .1),
        )
        ..lineTo(c.dx + w * .1, t + h)
        ..close();
      canvas.drawPath(gate, Paint()..color = sink(p.indigo, .4));
      for (final x in [.08, .86]) {
        canvas.drawRRect(
          RRect.fromLTRBR(
            l + w * x,
            t + h * .35,
            l + w * (x + .06),
            t + h * .48,
            const Radius.circular(4),
          ),
          Paint()..color = night ? const Color(0xFFFFD36B) : sink(p.indigo, .3),
        );
      }
      canvas.drawLine(
        Offset(l + w * .11, t + h * .15),
        Offset(l + w * .11, t - h * .08),
        line(sink(stone, .3), 2.5),
      );
      canvas.drawPath(
        Path()
          ..moveTo(l + w * .11, t - h * .08)
          ..lineTo(l + w * .24, t - h * .03)
          ..lineTo(l + w * .11, t + h * .02)
          ..close(),
        Paint()..color = tone,
      );
    case 'book':
      final page = night ? const Color(0xFFF3F0FF) : const Color(0xFFFFFFFF);
      final cover = Rect.fromLTWH(l, t + h * .1, w, h * .9);
      canvas.drawRRect(
        RRect.fromRectAndRadius(cover, const Radius.circular(8)),
        Paint()..color = tone,
      );
      for (final side in [-1.0, 1.0]) {
        final pg = Path()
          ..moveTo(c.dx, t + h * .16)
          ..quadraticBezierTo(
            c.dx + side * w * .24,
            t,
            c.dx + side * w * .47,
            t + h * .08,
          )
          ..lineTo(c.dx + side * w * .47, t + h * .9)
          ..quadraticBezierTo(
            c.dx + side * w * .24,
            t + h * .82,
            c.dx,
            t + h * .96,
          )
          ..close();
        canvas.drawPath(
          pg,
          lin(box, [page, Color.lerp(page, p.bodyShade, .3)!]),
        );
        for (var i = 0; i < 5; i++) {
          final y = t + h * (.3 + i * .11);
          canvas.drawLine(
            Offset(c.dx + side * w * .08, y),
            Offset(c.dx + side * w * .38, y - h * .03),
            line(const Color(0xFF9C98E0).withValues(alpha: .7), 2),
          );
        }
      }
    case 'scroll':
      final paper = night ? const Color(0xFFF2E6C9) : const Color(0xFFF4E4BC);
      final sheet = Rect.fromLTWH(l + w * .08, t + h * .1, w * .84, h * .8);
      canvas.drawRect(sheet, lin(sheet, [lift(paper, .3), paper]));
      for (var i = 0; i < 4; i++) {
        canvas.drawLine(
          Offset(sheet.left + w * .1, sheet.top + h * (.18 + i * .15)),
          Offset(sheet.right - w * .1, sheet.top + h * (.18 + i * .15)),
          line(const Color(0xFFB89A5E).withValues(alpha: .7), 2.5),
        );
      }
      for (final x in [l, l + w * .86]) {
        final roll = RRect.fromLTRBR(
          x,
          t,
          x + w * .14,
          t + h,
          Radius.circular(w * .07),
        );
        canvas.drawRRect(
          roll,
          Paint()
            ..shader = ui.Gradient.linear(
              Offset(x, 0),
              Offset(x + w * .14, 0),
              [sink(paper, .15), lift(paper, .4), sink(paper, .2)],
              const [0, .5, 1],
            ),
        );
      }
    case 'stall':
      final wood = night ? const Color(0xFFC79A6E) : const Color(0xFFB07E52);
      canvas.drawRect(
        Rect.fromLTWH(l + w * .08, t + h * .55, w * .84, h * .45),
        lin(box, [lift(wood, .2), wood]),
      );
      canvas.drawLine(
        Offset(l + w * .1, t + h * .25),
        Offset(l + w * .1, t + h),
        line(sink(wood, .2), s * .04),
      );
      canvas.drawLine(
        Offset(l + w * .9, t + h * .25),
        Offset(l + w * .9, t + h),
        line(sink(wood, .2), s * .04),
      );
      for (var i = 0; i < 6; i++) {
        final x = l + i * w / 6;
        final stripe = Path()
          ..moveTo(x, t + h * .08)
          ..lineTo(x + w / 6, t + h * .08)
          ..lineTo(x + w / 6, t + h * .3)
          ..quadraticBezierTo(x + w / 12, t + h * .38, x, t + h * .3)
          ..close();
        canvas.drawPath(stripe, Paint()..color = i.isEven ? tone : white);
      }
      for (var i = 0; i < 5; i++) {
        sphere(
          Offset(l + w * (.22 + i * .14), t + h * .5),
          s * .07,
          [p.coral, p.gold, p.mint][i % 3],
        );
      }
    case 'train':
      final paint = lin(box, [lift(tone, .3), tone]);
      canvas.drawRRect(
        RRect.fromLTRBR(
          l,
          t + h * .15,
          l + w * .45,
          t + h * .82,
          Radius.circular(s * .1),
        ),
        paint,
      );
      canvas.drawRRect(
        RRect.fromLTRBR(
          l + w * .5,
          t + h * .25,
          l + w,
          t + h * .82,
          Radius.circular(s * .08),
        ),
        paint,
      );
      for (final x in [.08, .24, .58, .76]) {
        canvas.drawRRect(
          RRect.fromLTRBR(
            l + w * x,
            t + h * .28,
            l + w * (x + .12),
            t + h * .5,
            const Radius.circular(5),
          ),
          Paint()..color = p.screen,
        );
      }
      for (final x in [.1, .32, .6, .86]) {
        canvas.drawCircle(
          Offset(l + w * x, t + h * .86),
          h * .13,
          Paint()..color = sink(p.indigo, .4),
        );
        canvas.drawCircle(
          Offset(l + w * x, t + h * .86),
          h * .05,
          Paint()..color = p.body,
        );
      }
      final puff = math.sin(time * 3) * 3;
      for (var i = 0; i < 3; i++) {
        canvas.drawCircle(
          Offset(l + w * (.12 - i * .06), t + h * (.05 - i * .08) + puff),
          s * (.07 + i * .03),
          Paint()..color = white.withValues(alpha: .55 - i * .15),
        );
      }
    case 'terminal':
      final win = RRect.fromRectAndRadius(box, Radius.circular(s * .08));
      glow(Path()..addRRect(win), tone, .5);
      canvas.drawRRect(win, Paint()..color = const Color(0xFF1B1846));
      canvas.drawRRect(
        RRect.fromLTRBAndCorners(
          l,
          t,
          l + w,
          t + h * .16,
          topLeft: Radius.circular(s * .08),
          topRight: Radius.circular(s * .08),
        ),
        Paint()..color = const Color(0xFF2C2870),
      );
      for (final (i, col) in [p.coral, p.gold, p.mint].indexed) {
        canvas.drawCircle(
          Offset(l + w * (.06 + i * .05), t + h * .08),
          s * .025,
          Paint()..color = col,
        );
      }
      final widths = [.5, .7, .35, .6, .25];
      for (var i = 0; i < widths.length; i++) {
        final y = t + h * (.28 + i * .13);
        canvas.drawRRect(
          RRect.fromLTRBR(
            l + w * .08,
            y,
            l + w * (.08 + widths[i] * .8),
            y + h * .055,
            const Radius.circular(3),
          ),
          Paint()
            ..color = [
              p.mint,
              p.lilac,
              p.gold,
              p.lilac,
              tone,
            ][i].withValues(alpha: .85),
        );
      }
      if ((time * 1.5).floor().isEven) {
        canvas.drawRect(
          Rect.fromLTWH(l + w * .3, t + h * .8, w * .04, h * .08),
          Paint()..color = white,
        );
      }
    case 'chip':
      final core = Rect.fromCenter(center: c, width: w * .66, height: h * .66);
      for (var i = 0; i < 5; i++) {
        final k = core.left + core.width * (.12 + i * .19);
        final pin = line(
          night ? const Color(0xFFD9D6FF) : const Color(0xFF8C86C8),
          s * .035,
        );
        canvas.drawLine(Offset(k, core.top), Offset(k, t), pin);
        canvas.drawLine(Offset(k, core.bottom), Offset(k, t + h), pin);
        final y = core.top + core.height * (.12 + i * .19);
        canvas.drawLine(Offset(core.left, y), Offset(l, y), pin);
        canvas.drawLine(Offset(core.right, y), Offset(l + w, y), pin);
      }
      final chipP = Path()
        ..addRRect(RRect.fromRectAndRadius(core, Radius.circular(s * .06)));
      glow(chipP, tone, .7);
      canvas.drawPath(
        chipP,
        lin(core, [const Color(0xFF3B3690), const Color(0xFF1E1A55)]),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          core.deflate(core.width * .2),
          Radius.circular(s * .03),
        ),
        lin(core, [lift(tone, .3), tone]),
      );
  }
  return true;
}
