import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../stage/palette.dart';

/// The box a prop of [kind] fills around its centre, for a prop [s] units
/// tall at size 1. Links stop at it and labels keep out of it.
Size propSize(String kind, double s) {
  final (w, h) = switch (kind) {
    'laptop' => (1.35, .95),
    'phone' => (.58, 1.0),
    'server' => (.8, 1.2),
    'router' => (1.25, .7),
    'database' => (.9, 1.1),
    'document' || 'note' => (.78, 1.0),
    'person' => (.66, 1.25),
    'house' => (1.15, 1.05),
    'factory' => (1.4, 1.05),
    'tree' => (.95, 1.25),
    'mountain' => (1.6, 1.05),
    'cloud' => (1.5, .85),
    'car' => (1.5, .72),
    'ship' => (1.5, .9),
    'battery' => (1.2, .6),
    'flask' => (.85, 1.1),
    'bulb' => (.75, 1.1),
    'flag' => (.8, 1.2),
    'pin' => (.7, 1.0),
    _ => (1.0, 1.0),
  };
  return Size(w * s, h * s);
}

/// Draws an illustrated prop centred at [c], [s] units tall at size 1.
/// Objects are lit like the rest of the stage: glowing at night, with a soft
/// contact shadow by day. [tone] tints the part that carries meaning.
void paintProp(
  Canvas canvas,
  String kind,
  Offset c,
  double s,
  StagePalette p,
  Color tone,
  double time,
  int seed,
) {
  final size = propSize(kind, s);
  final box = Rect.fromCenter(
    center: c,
    width: size.width,
    height: size.height,
  );
  final grounded = !{
    'cloud',
    'sun',
    'moon',
    'star',
    'note',
    'drop',
    'heart',
    'leaf',
    'coin',
    'gear',
    'magnet',
    'bulb',
    'ball',
  }.contains(kind);
  if (grounded) {
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(c.dx, box.bottom + 2),
        width: size.width * 1.05,
        height: s * .12,
      ),
      Paint()
        ..color = p.shade
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
  }
  final body = p.body, shadeC = p.bodyShade;
  Paint grad(Rect r, Color a, Color b) =>
      Paint()..shader = ui.Gradient.linear(r.topCenter, r.bottomCenter, [a, b]);
  void glow(Path path, Color col, [double k = 1]) {
    if (p.glow > .5) {
      canvas.drawPath(
        path,
        Paint()
          ..color = col.withValues(alpha: .4 * k)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
      );
    }
  }

  RRect rr(double l, double t, double w, double h, double r) =>
      RRect.fromLTRBR(l, t, l + w, t + h, Radius.circular(r));
  final l = box.left, t = box.top, w = box.width, h = box.height;
  final light = Color.lerp(tone, const Color(0xFFFFFFFF), .4)!;

  switch (kind) {
    case 'laptop':
      final lid = rr(l + w * .1, t, w * .8, h * .74, s * .07);
      canvas.drawRRect(lid, grad(lid.outerRect, body, shadeC));
      final scr = rr(l + w * .16, t + h * .08, w * .68, h * .58, s * .04);
      glow(Path()..addRRect(scr), tone, .6);
      canvas.drawRRect(
        scr,
        grad(scr.outerRect, Color.lerp(p.screen, tone, .25)!, p.screen),
      );
      final base = rr(l, t + h * .76, w, h * .16, s * .05);
      canvas.drawRRect(base, grad(base.outerRect, body, shadeC));
    case 'phone':
      final b = rr(l, t, w, h, s * .1);
      canvas.drawRRect(b, grad(b.outerRect, body, shadeC));
      final scr = rr(l + w * .1, t + h * .1, w * .8, h * .76, s * .05);
      glow(Path()..addRRect(scr), tone, .5);
      canvas.drawRRect(
        scr,
        grad(scr.outerRect, Color.lerp(p.screen, tone, .3)!, p.screen),
      );
    case 'server':
      final b = rr(l, t, w, h, s * .08);
      canvas.drawRRect(b, grad(b.outerRect, body, shadeC));
      for (var i = 0; i < 3; i++) {
        final y = t + h * (.14 + i * .27);
        final slot = rr(l + w * .14, y, w * .72, h * .17, s * .04);
        canvas.drawRRect(slot, Paint()..color = p.screen);
        final on = (math.sin(time * 3 + i * 1.7 + seed) + 1) / 2;
        final led = Offset(l + w * .74, y + h * .085);
        canvas.drawCircle(
          led,
          s * .03,
          Paint()
            ..color = Color.lerp(p.mint, const Color(0xFFFFFFFF), on * .4)!,
        );
        canvas.drawRRect(
          rr(l + w * .22, y + h * .065, w * .32, h * .04, 2),
          Paint()..color = p.indigo.withValues(alpha: .8),
        );
      }
    case 'router':
      final b = rr(l, t + h * .35, w, h * .65, s * .1);
      for (final x in [.25, .75]) {
        canvas.drawLine(
          Offset(l + w * x, t + h * .4),
          Offset(l + w * (x + (x < .5 ? -.08 : .08)), t),
          Paint()
            ..strokeWidth = s * .05
            ..strokeCap = StrokeCap.round
            ..color = shadeC,
        );
      }
      canvas.drawRRect(b, grad(b.outerRect, body, shadeC));
      for (var i = 0; i < 4; i++) {
        final on = (math.sin(time * 4 + i * 1.3 + seed) + 1) / 2;
        canvas.drawCircle(
          Offset(l + w * (.22 + i * .14), t + h * .68),
          s * .035,
          Paint()..color = Color.lerp(tone, p.mint, on)!,
        );
      }
    case 'database':
      final rx = w / 2, ry = h * .14;
      for (var i = 2; i >= 0; i--) {
        final top = t + ry + i * h * .24;
        final r = Rect.fromLTWH(l, top, w, h * .3);
        canvas.drawRect(r, grad(r, body, shadeC));
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(c.dx, top + h * .3),
            width: w,
            height: ry * 2,
          ),
          Paint()..color = shadeC,
        );
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(c.dx, top),
            width: rx * 2,
            height: ry * 2,
          ),
          Paint()..color = i == 0 ? light : body,
        );
      }
    case 'document' || 'note':
      final b = Path()
        ..moveTo(l, t)
        ..lineTo(l + w * .7, t)
        ..lineTo(l + w, t + h * .24)
        ..lineTo(l + w, t + h)
        ..lineTo(l, t + h)
        ..close();
      canvas.drawPath(b, grad(box, body, shadeC));
      for (var i = 0; i < 4; i++) {
        canvas.drawLine(
          Offset(l + w * .16, t + h * (.38 + i * .14)),
          Offset(l + w * (i == 3 ? .55 : .84), t + h * (.38 + i * .14)),
          Paint()
            ..strokeWidth = s * .035
            ..strokeCap = StrokeCap.round
            ..color = i == 0 ? tone : p.indigo.withValues(alpha: .35),
        );
      }
    case 'person':
      final head = Offset(c.dx, t + h * .17);
      canvas.drawCircle(
        head,
        w * .26,
        Paint()..color = const Color(0xFFF2C4A0),
      );
      final torso = Path()
        ..moveTo(l + w * .08, t + h)
        ..quadraticBezierTo(l + w * .02, t + h * .38, c.dx, t + h * .38)
        ..quadraticBezierTo(l + w * .98, t + h * .38, l + w * .92, t + h)
        ..close();
      canvas.drawPath(
        torso,
        grad(Rect.fromLTWH(l, t + h * .38, w, h * .62), light, tone),
      );
    case 'house':
      final wall = Rect.fromLTWH(l + w * .1, t + h * .42, w * .8, h * .58);
      canvas.drawRect(wall, grad(wall, body, shadeC));
      final roof = Path()
        ..moveTo(l, t + h * .46)
        ..lineTo(c.dx, t)
        ..lineTo(l + w, t + h * .46)
        ..close();
      canvas.drawPath(roof, grad(Rect.fromLTWH(l, t, w, h * .46), light, tone));
      final win = rr(l + w * .22, t + h * .55, w * .2, h * .18, 3);
      glow(Path()..addRRect(win), p.gold);
      canvas.drawRRect(
        win,
        Paint()..color = p.isNight ? p.goldLight : p.screen,
      );
      canvas.drawRRect(
        rr(l + w * .56, t + h * .62, w * .2, h * .38, 3),
        Paint()..color = p.indigoDeep,
      );
    case 'factory':
      final b = Rect.fromLTWH(l, t + h * .45, w, h * .55);
      canvas.drawRect(b, grad(b, body, shadeC));
      final roof = Path()..moveTo(l, t + h * .45);
      for (var i = 0; i < 3; i++) {
        roof
          ..lineTo(l + w * (i / 3), t + h * .28)
          ..lineTo(l + w * ((i + 1) / 3), t + h * .45);
      }
      canvas.drawPath(roof..close(), Paint()..color = shadeC);
      canvas.drawRect(
        Rect.fromLTWH(l + w * .72, t, w * .12, h * .5),
        grad(
          Rect.fromLTWH(l, t, w, h),
          tone,
          Color.lerp(tone, const Color(0xFF000000), .25)!,
        ),
      );
      for (var i = 0; i < 3; i++) {
        final ph = (time * .25 + i / 3) % 1;
        canvas.drawCircle(
          Offset(l + w * .78 + ph * s * .3, t - ph * s * .45),
          s * (.06 + ph * .08),
          Paint()..color = p.inkFaint.withValues(alpha: .35 * (1 - ph)),
        );
      }
      for (var i = 0; i < 3; i++) {
        final win = rr(l + w * (.1 + i * .2), t + h * .62, w * .12, h * .14, 2);
        glow(Path()..addRRect(win), p.gold, .5);
        canvas.drawRRect(
          win,
          Paint()..color = p.isNight ? p.goldLight : p.screen,
        );
      }
    case 'tree':
      canvas.drawRRect(
        rr(c.dx - w * .07, t + h * .55, w * .14, h * .45, 4),
        Paint()..color = const Color(0xFF8A5A3C),
      );
      final sway = math.sin(time * .9 + seed) * s * .02;
      for (final (dx, dy, r) in [
        (-.18, .42, .3),
        (.18, .42, .3),
        (0.0, .28, .36),
      ]) {
        final cc = Offset(c.dx + w * dx + sway, t + h * dy);
        canvas.drawCircle(
          cc,
          w * r,
          Paint()
            ..shader = ui.Gradient.radial(
              cc - Offset(w * .1, w * .12),
              w * r * 1.3,
              [Color.lerp(p.foliage, const Color(0xFFFFFFFF), .25)!, p.foliage],
            ),
        );
      }
    case 'mountain':
      final back = Path()
        ..moveTo(l + w * .35, t + h)
        ..lineTo(l + w * .72, t + h * .2)
        ..lineTo(l + w, t + h)
        ..close();
      canvas.drawPath(back, Paint()..color = p.hillFar);
      final front = Path()
        ..moveTo(l, t + h)
        ..lineTo(l + w * .38, t)
        ..lineTo(l + w * .78, t + h)
        ..close();
      canvas.drawPath(
        front,
        grad(
          box,
          Color.lerp(p.hillNear, const Color(0xFFFFFFFF), .15)!,
          p.hillNear,
        ),
      );
      final snow = Path()
        ..moveTo(l + w * .38, t)
        ..lineTo(l + w * .29, t + h * .25)
        ..lineTo(l + w * .35, t + h * .21)
        ..lineTo(l + w * .4, t + h * .27)
        ..lineTo(l + w * .47, t + h * .23)
        ..close();
      canvas.drawPath(snow, Paint()..color = const Color(0xFFF8F7FF));
    case 'cloud':
      final drift = math.sin(time * .4 + seed) * s * .05;
      final col = p.isNight ? const Color(0xFFDCD9FF) : const Color(0xFFFFFFFF);
      final path = Path();
      for (final (dx, dy, r) in [
        (-.28, .12, .22),
        (0.0, -.06, .3),
        (.27, .1, .22),
        (.05, .16, .24),
      ]) {
        path.addOval(
          Rect.fromCircle(
            center: Offset(c.dx + w * dx + drift, c.dy + h * dy),
            radius: w * r,
          ),
        );
      }
      if (p.dropShadow) {
        canvas.drawPath(
          path.shift(const Offset(0, 4)),
          Paint()
            ..color = p.shade
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
        );
      }
      canvas.drawPath(path, Paint()..color = col);
    case 'sun':
      final r = s * .3;
      final turn = time * .2;
      for (var i = 0; i < 10; i++) {
        final a = turn + i * math.pi / 5;
        canvas.drawLine(
          c + Offset(math.cos(a), math.sin(a)) * r * 1.3,
          c + Offset(math.cos(a), math.sin(a)) * r * 1.65,
          Paint()
            ..strokeWidth = s * .05
            ..strokeCap = StrokeCap.round
            ..color = p.gold,
        );
      }
      canvas.drawCircle(
        c,
        r * 1.5,
        Paint()
          ..color = p.gold.withValues(alpha: .25)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
      );
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = ui.Gradient.radial(c - Offset(r * .3, r * .3), r * 1.4, [
            p.goldLight,
            p.goldDeep,
          ]),
      );
    case 'moon':
      final r = s * .36;
      canvas.drawCircle(
        c,
        r * 1.4,
        Paint()
          ..color = const Color(0x55FFF6D8)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
      );
      canvas.drawCircle(c, r, Paint()..color = const Color(0xFFFFF3CF));
      for (final (dx, dy, rr0) in [
        (-.3, -.2, .18),
        (.25, .25, .13),
        (.2, -.3, .08),
      ]) {
        canvas.drawCircle(
          c + Offset(r * dx, r * dy),
          r * rr0,
          Paint()..color = const Color(0xFFEEDFB4),
        );
      }
    case 'star':
      final path = Path();
      for (var i = 0; i < 10; i++) {
        final a = -math.pi / 2 + i * math.pi / 5;
        final rad = i.isEven ? s * .48 : s * .2;
        final q = c + Offset(math.cos(a), math.sin(a)) * rad;
        i == 0 ? path.moveTo(q.dx, q.dy) : path.lineTo(q.dx, q.dy);
      }
      path.close();
      glow(path, p.gold);
      canvas.drawPath(
        path,
        Paint()
          ..shader = ui.Gradient.radial(c, s * .5, [p.goldLight, p.goldDeep]),
      );
    case 'flask':
      final neck = rr(c.dx - w * .14, t, w * .28, h * .4, 3);
      final bulb = Path()
        ..moveTo(c.dx - w * .14, t + h * .36)
        ..lineTo(l, t + h * .92)
        ..quadraticBezierTo(l, t + h, l + w * .1, t + h)
        ..lineTo(l + w * .9, t + h)
        ..quadraticBezierTo(l + w, t + h, l + w, t + h * .92)
        ..lineTo(c.dx + w * .14, t + h * .36)
        ..close();
      canvas.drawPath(
        bulb,
        Paint()..color = p.glass.withValues(alpha: p.isNight ? .22 : .7),
      );
      final liquid = Path()
        ..moveTo(l + w * .2, t + h * .64)
        ..lineTo(l + w * .8, t + h * .64)
        ..lineTo(l + w, t + h * .92)
        ..quadraticBezierTo(l + w, t + h, l + w * .9, t + h)
        ..lineTo(l + w * .1, t + h)
        ..quadraticBezierTo(l, t + h, l, t + h * .92)
        ..close();
      glow(liquid, tone);
      canvas.drawPath(
        liquid,
        grad(Rect.fromLTWH(l, t + h * .64, w, h * .36), light, tone),
      );
      canvas.drawRRect(
        neck,
        Paint()..color = p.glass.withValues(alpha: p.isNight ? .22 : .7),
      );
      for (var i = 0; i < 3; i++) {
        final ph = (time * .5 + i / 3 + seed % 7 / 7) % 1;
        canvas.drawCircle(
          Offset(l + w * (.35 + i * .15), t + h * (.95 - ph * .3)),
          s * .03,
          Paint()..color = const Color(0xCCFFFFFF),
        );
      }
      canvas.drawPath(
        bulb,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = p.bodyShade,
      );
    case 'bulb':
      final g = Offset(c.dx, t + h * .38);
      final path = Path()..addOval(Rect.fromCircle(center: g, radius: w * .45));
      glow(path, tone, 1.4);
      canvas.drawPath(
        path,
        Paint()
          ..shader = ui.Gradient.radial(
            g - Offset(w * .12, w * .12),
            w * .6,
            [const Color(0xFFFFFFFF), light, tone],
            const [0, .45, 1],
          ),
      );
      canvas.drawRRect(
        rr(c.dx - w * .2, t + h * .76, w * .4, h * .24, 4),
        Paint()..color = shadeC,
      );
    case 'gear':
      final turn = time * .5;
      final path = Path();
      const teeth = 8;
      for (var i = 0; i < teeth * 2; i++) {
        final a = turn + i * math.pi / teeth;
        final rad = i.isEven ? s * .5 : s * .38;
        final q1 = c + Offset(math.cos(a - .18), math.sin(a - .18)) * rad;
        final q2 = c + Offset(math.cos(a + .18), math.sin(a + .18)) * rad;
        i == 0 ? path.moveTo(q1.dx, q1.dy) : path.lineTo(q1.dx, q1.dy);
        path.lineTo(q2.dx, q2.dy);
      }
      path.close();
      canvas.drawPath(
        path,
        Paint()..shader = ui.Gradient.radial(c, s * .5, [light, tone]),
      );
      canvas.drawCircle(
        c,
        s * .15,
        Paint()..color = p.isNight ? p.skyBottom : p.body,
      );
    case 'coin':
      final path = Path()..addOval(Rect.fromCircle(center: c, radius: s * .42));
      glow(path, p.gold);
      canvas.drawPath(
        path,
        Paint()
          ..shader = ui.Gradient.radial(c - Offset(s * .12, s * .12), s * .5, [
            p.goldLight,
            p.goldDeep,
          ]),
      );
      canvas.drawCircle(
        c,
        s * .3,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * .04
          ..color = const Color(0x66FFFFFF),
      );
    case 'pin':
      final head = Offset(c.dx, t + w * .5);
      final path = Path()
        ..moveTo(c.dx, t + h)
        ..quadraticBezierTo(l, t + h * .55, l, head.dy)
        ..arcToPoint(Offset(l + w, head.dy), radius: Radius.circular(w / 2))
        ..quadraticBezierTo(l + w, t + h * .55, c.dx, t + h)
        ..close();
      glow(path, tone);
      canvas.drawPath(path, grad(box, light, tone));
      canvas.drawCircle(head, w * .18, Paint()..color = p.body);
    case 'flag':
      canvas.drawLine(
        Offset(l + w * .1, t),
        Offset(l + w * .1, t + h),
        Paint()
          ..strokeWidth = s * .05
          ..strokeCap = StrokeCap.round
          ..color = shadeC,
      );
      final wave = math.sin(time * 2.4 + seed) * s * .04;
      final cloth = Path()
        ..moveTo(l + w * .1, t + h * .04)
        ..quadraticBezierTo(l + w * .5, t + wave, l + w, t + h * .1)
        ..lineTo(l + w, t + h * .46)
        ..quadraticBezierTo(
          l + w * .5,
          t + h * .38 - wave,
          l + w * .1,
          t + h * .44,
        )
        ..close();
      canvas.drawPath(cloth, grad(box, light, tone));
    case 'clock':
      final face = Path()..addOval(Rect.fromCircle(center: c, radius: s * .45));
      canvas.drawPath(face, Paint()..color = body);
      canvas.drawPath(
        face,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * .06
          ..color = tone,
      );
      final a = time * .6;
      canvas.drawLine(
        c,
        c + Offset(math.sin(a), -math.cos(a)) * s * .32,
        Paint()
          ..strokeWidth = s * .035
          ..strokeCap = StrokeCap.round
          ..color = objectInkDark,
      );
      canvas.drawLine(
        c,
        c + Offset(math.sin(a / 12), -math.cos(a / 12)) * s * .2,
        Paint()
          ..strokeWidth = s * .05
          ..strokeCap = StrokeCap.round
          ..color = objectInkDark,
      );
    case 'ball':
      final path = Path()..addOval(Rect.fromCircle(center: c, radius: s * .4));
      glow(path, tone);
      canvas.drawPath(
        path,
        Paint()
          ..shader = ui.Gradient.radial(
            c - Offset(s * .14, s * .16),
            s * .55,
            [const Color(0xFFFFFFFF), light, tone],
            const [0, .45, 1],
          ),
      );
    case 'box':
      final front = rr(l, t + h * .25, w * .8, h * .75, 4);
      final top = Path()
        ..moveTo(l, t + h * .25)
        ..lineTo(l + w * .2, t)
        ..lineTo(l + w, t)
        ..lineTo(l + w * .8, t + h * .25)
        ..close();
      final side = Path()
        ..moveTo(l + w * .8, t + h * .25)
        ..lineTo(l + w, t)
        ..lineTo(l + w, t + h * .75)
        ..lineTo(l + w * .8, t + h)
        ..close();
      canvas.drawPath(
        side,
        Paint()..color = Color.lerp(tone, const Color(0xFF000000), .2)!,
      );
      canvas.drawPath(top, Paint()..color = light);
      canvas.drawRRect(
        front,
        grad(
          front.outerRect,
          Color.lerp(tone, const Color(0xFFFFFFFF), .2)!,
          tone,
        ),
      );
    case 'car':
      final bodyPath = Path()
        ..moveTo(l, t + h * .78)
        ..lineTo(l, t + h * .5)
        ..quadraticBezierTo(l + w * .02, t + h * .38, l + w * .18, t + h * .36)
        ..lineTo(l + w * .3, t + h * .06)
        ..lineTo(l + w * .7, t + h * .06)
        ..lineTo(l + w * .82, t + h * .36)
        ..quadraticBezierTo(l + w, t + h * .4, l + w, t + h * .55)
        ..lineTo(l + w, t + h * .78)
        ..close();
      canvas.drawPath(bodyPath, grad(box, light, tone));
      canvas.drawPath(
        Path()
          ..moveTo(l + w * .34, t + h * .14)
          ..lineTo(l + w * .66, t + h * .14)
          ..lineTo(l + w * .74, t + h * .36)
          ..lineTo(l + w * .26, t + h * .36)
          ..close(),
        Paint()..color = p.screen,
      );
      for (final x in [.24, .76]) {
        canvas.drawCircle(
          Offset(l + w * x, t + h * .8),
          h * .2,
          Paint()..color = const Color(0xFF2A2840),
        );
        canvas.drawCircle(
          Offset(l + w * x, t + h * .8),
          h * .08,
          Paint()..color = shadeC,
        );
      }
    case 'ship':
      final hull = Path()
        ..moveTo(l, t + h * .55)
        ..lineTo(l + w, t + h * .55)
        ..lineTo(l + w * .85, t + h)
        ..lineTo(l + w * .12, t + h)
        ..close();
      canvas.drawPath(
        hull,
        grad(box, tone, Color.lerp(tone, const Color(0xFF000000), .25)!),
      );
      canvas.drawRRect(
        rr(l + w * .25, t + h * .3, w * .45, h * .25, 4),
        Paint()..color = body,
      );
      canvas.drawRect(
        Rect.fromLTWH(l + w * .5, t, w * .1, h * .3),
        Paint()..color = p.coral,
      );
    case 'heart':
      final path = Path()
        ..moveTo(c.dx, t + h * .95)
        ..cubicTo(
          l - w * .1,
          t + h * .55,
          l + w * .05,
          t - h * .05,
          c.dx,
          t + h * .25,
        )
        ..cubicTo(
          l + w * .95,
          t - h * .05,
          l + w * 1.1,
          t + h * .55,
          c.dx,
          t + h * .95,
        )
        ..close();
      final beat = 1 + .04 * math.max(0, math.sin(time * 5));
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.scale(beat);
      canvas.translate(-c.dx, -c.dy);
      glow(path, p.coral);
      canvas.drawPath(
        path,
        grad(box, Color.lerp(p.coral, const Color(0xFFFFFFFF), .3)!, p.coral),
      );
      canvas.restore();
    case 'drop':
      // A droplet: a round bottom drawn up to a point.
      final r = w * .42;
      final bottom = Offset(c.dx, t + h - r);
      final path = Path()
        ..moveTo(c.dx, t)
        ..cubicTo(c.dx + r * .5, t + h * .3, c.dx + r, bottom.dy - r * .5, c.dx + r, bottom.dy)
        ..arcToPoint(Offset(c.dx - r, bottom.dy), radius: Radius.circular(r))
        ..cubicTo(c.dx - r, bottom.dy - r * .5, c.dx - r * .5, t + h * .3, c.dx, t)
        ..close();
      final col = const Color(0xFF5BB8FF);
      glow(path, col);
      canvas.drawPath(
        path,
        grad(box, Color.lerp(col, const Color(0xFFFFFFFF), .45)!, col),
      );
    case 'leaf':
      final path = Path()
        ..moveTo(l + w * .1, t + h * .9)
        ..quadraticBezierTo(l, t + h * .1, l + w * .9, t + h * .1)
        ..quadraticBezierTo(l + w, t + h * .9, l + w * .1, t + h * .9)
        ..close();
      canvas.drawPath(
        path,
        grad(box, Color.lerp(p.mint, const Color(0xFFFFFFFF), .3)!, p.mint),
      );
      canvas.drawLine(
        Offset(l + w * .1, t + h * .9),
        Offset(l + w * .75, t + h * .25),
        Paint()
          ..strokeWidth = 2
          ..color = const Color(0x66FFFFFF),
      );
    case 'battery':
      final b = rr(l, t, w * .9, h, s * .08);
      canvas.drawRRect(b, grad(b.outerRect, body, shadeC));
      canvas.drawRRect(
        rr(l + w * .9, t + h * .3, w * .1, h * .4, 3),
        Paint()..color = shadeC,
      );
      final fillW = (w * .9 - s * .12) * .7;
      final charge = rr(l + s * .06, t + s * .06, fillW, h - s * .12, s * .05);
      glow(Path()..addRRect(charge), p.mint, .6);
      canvas.drawRRect(
        charge,
        grad(
          charge.outerRect,
          Color.lerp(p.mint, const Color(0xFFFFFFFF), .3)!,
          p.mint,
        ),
      );
    case 'magnet':
      final path = Path()
        ..moveTo(l, t)
        ..lineTo(l + w * .32, t)
        ..lineTo(l + w * .32, t + h * .5)
        ..arcToPoint(
          Offset(l + w * .68, t + h * .5),
          radius: Radius.circular(w * .18),
          clockwise: false,
        )
        ..lineTo(l + w * .68, t)
        ..lineTo(l + w, t)
        ..lineTo(l + w, t + h * .5)
        ..arcToPoint(Offset(l, t + h * .5), radius: Radius.circular(w * .5))
        ..close();
      canvas.drawPath(path, Paint()..color = p.coral);
      canvas.drawRect(
        Rect.fromLTWH(l, t, w * .32, h * .2),
        Paint()..color = body,
      );
      canvas.drawRect(
        Rect.fromLTWH(l + w * .68, t, w * .32, h * .2),
        Paint()..color = body,
      );
    default:
      final b = rr(l, t, w, h, s * .12);
      canvas.drawRRect(b, grad(b.outerRect, light, tone));
  }
}

/// Dark ink for strokes drawn on a light object.
const objectInkDark = Color(0xFF211F63);
