import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../motion/ambient.dart';
import 'landscape.dart';
import 'palette.dart';
import 'stage.dart';
import 'studio.dart';

/// The places a scene can stand in, each picked with one word that fits the
/// topic. Every setting has a day and a night version that follow the app
/// theme, keeps its detail at the edges and stays calm in the middle, so
/// text in front of it keeps the palette's contrast: night versions are no
/// lighter than the night sky, day versions no darker than the day sky.
const settings = {
  'sky': 'open sky over rolling land: motion, weather, travel, plants',
  'studio': 'a soft lit backdrop: maths, charts, algorithms, language',
  'space': 'deep space with stars and a planet: astronomy, gravity, orbits',
  'sea': 'underwater with light rays and bubbles: fish, waves, buoyancy',
  'body': 'inside a cell or the body: cells, organs, blood, microbes',
  'lab': 'a lab bench against a tiled wall: experiments, chemistry, circuits',
  'city': 'a city skyline: networks, economics, people, history after 1800',
  'map': 'a map table: routes, trade, wars, empires, geography',
  'stars': 'a quiet night sky over a dark horizon: music, poems, calm topics',
};

/// Paints the setting [name] (one of [settings]; 'field' is an older name
/// for 'sky') behind a scene, with the land or floor at [horizon].
class Setting extends StatelessWidget {
  const Setting(this.name, {super.key, required this.horizon, this.seed = 7});
  final String name;
  final double horizon;
  final int seed;

  @override
  Widget build(BuildContext context) {
    switch (name) {
      case 'sky' || 'field':
        return Landscape(
          horizon: horizon,
          hills: true,
          grass: true,
          rim: true,
          trees: const [.06, .93],
          seed: seed,
        );
      case 'studio':
        return Studio(seed: seed);
    }
    final view = SceneView.of(context);
    return Positioned.fill(
      child: IgnorePointer(
        child: CustomPaint(
          painter: _SettingPainter(
            name,
            view.palette,
            view.ambient,
            horizon,
            seed,
          ),
        ),
      ),
    );
  }
}

class _SettingPainter extends CustomPainter {
  _SettingPainter(this.name, this.p, this.t, this.horizon, this.seed);
  final String name;
  final StagePalette p;
  final double t, horizon;
  final int seed;

  bool get night => p.isNight;

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(seed);
    switch (name) {
      case 'space':
        _space(canvas, size, rnd);
      case 'sea':
        _sea(canvas, size, rnd);
      case 'body':
        _body(canvas, size, rnd);
      case 'lab':
        _lab(canvas, size, rnd);
      case 'city':
        _city(canvas, size, rnd);
      case 'map':
        _map(canvas, size, rnd);
      case 'stars':
        _stars(canvas, size, rnd);
    }
  }

  // Shared strokes ------------------------------------------------------------

  void _fill(Canvas c, Size s, List<Color> colors, [List<double>? stops]) {
    c.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, s.height),
          colors,
          stops,
        ),
    );
  }

  void _glow(Canvas c, Offset at, double r, Color color, double alpha) {
    c.drawCircle(
      at,
      r,
      Paint()
        ..shader = ui.Gradient.radial(at, r, [
          color.withValues(alpha: alpha),
          color.withValues(alpha: 0),
        ]),
    );
  }

  void _starfield(
    Canvas c,
    Size s,
    math.Random rnd, {
    required int count,
    double bottom = .9,
    double alpha = .7,
  }) {
    for (var i = 0; i < count; i++) {
      final x = rnd.nextDouble() * s.width;
      final y = rnd.nextDouble() * s.height * bottom;
      final r = .6 + rnd.nextDouble() * 1.2;
      final a = (.25 + .5 * Ambient.twinkle(t, i)) * alpha;
      c.drawCircle(
        Offset(x, y),
        r,
        Paint()..color = Color.fromRGBO(255, 255, 255, a),
      );
    }
  }

  /// A soft vignette that darkens (night) or warms (day) the corners, which
  /// pulls the eye to the middle.
  void _vignette(Canvas c, Size s, Color color, double alpha) {
    final center = Offset(s.width / 2, s.height * .48);
    c.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = ui.Gradient.radial(
          center,
          s.longestSide * .72,
          [color.withValues(alpha: 0), color.withValues(alpha: alpha)],
          const [.55, 1],
        ),
    );
  }

  // Space ---------------------------------------------------------------------

  void _space(Canvas c, Size s, math.Random rnd) {
    final w = s.width, h = s.height;
    _fill(
      c,
      s,
      night
          ? const [Color(0xFF0E0B33), Color(0xFF1A1452), Color(0xFF120E3C)]
          : const [Color(0xFFDCD8FF), Color(0xFFEDE9FF), Color(0xFFF7F1FF)],
      const [0, .55, 1],
    );
    // Nebula washes at two corners.
    _glow(
      c,
      Offset(w * .12, h * .2),
      w * .32,
      night ? const Color(0xFF7B3FD6) : const Color(0xFFC6B6FF),
      night ? .26 : .45,
    );
    _glow(
      c,
      Offset(w * .9, h * .78),
      w * .3,
      night ? const Color(0xFF2E7BD6) : const Color(0xFFB8DDFF),
      night ? .22 : .45,
    );
    _starfield(c, s, rnd, count: night ? 140 : 40, alpha: night ? .9 : .5);
    // A planet rising from the bottom right corner.
    final pc = Offset(w * 1.02, h * 1.18);
    final pr = h * .42;
    final planet = Path()..addOval(Rect.fromCircle(center: pc, radius: pr));
    c.drawPath(
      planet,
      Paint()
        ..shader =
            ui.Gradient.radial(pc - Offset(pr * .5, pr * .55), pr * 1.4, [
              night ? const Color(0xFF4F45C8) : const Color(0xFFB9B0FF),
              night ? const Color(0xFF1D1660) : const Color(0xFF8E84E8),
            ]),
    );
    c.drawCircle(
      pc,
      pr + 6,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..color = (night ? const Color(0xFF8C86FF) : const Color(0xFFFFFFFF))
            .withValues(alpha: .18),
    );
    // A thin ring.
    c.save();
    c.translate(pc.dx, pc.dy);
    c.rotate(-.35);
    c.drawOval(
      Rect.fromCenter(center: Offset.zero, width: pr * 3.1, height: pr * .5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = (night ? const Color(0xFFB9B4FF) : const Color(0xFF6E64D8))
            .withValues(alpha: .3),
    );
    c.restore();
    if (night) _vignette(c, s, const Color(0xFF07051C), .5);
  }

  // Sea -----------------------------------------------------------------------

  void _sea(Canvas c, Size s, math.Random rnd) {
    final w = s.width, h = s.height;
    _fill(
      c,
      s,
      night
          ? const [Color(0xFF123A6E), Color(0xFF0C2A55), Color(0xFF081C3E)]
          : const [Color(0xFF9FE3F2), Color(0xFFBDEBF2), Color(0xFFD9F4EE)],
      const [0, .5, 1],
    );
    // Light falling through the surface.
    for (var i = 0; i < 5; i++) {
      final x = w * (.12 + i * .2) + math.sin(t * .3 + i) * 12;
      final ray = Path()
        ..moveTo(x - 18, 0)
        ..lineTo(x + 26, 0)
        ..lineTo(x + 110 + i * 10, h)
        ..lineTo(x + 20 + i * 10, h)
        ..close();
      c.drawPath(
        ray,
        Paint()
          ..shader = ui.Gradient.linear(Offset(x, 0), Offset(x, h * .9), [
            const Color(0xFFFFFFFF).withValues(alpha: night ? .07 : .3),
            const Color(0x00FFFFFF),
          ]),
      );
    }
    // The surface shimmer.
    c.drawRect(
      Rect.fromLTWH(0, 0, w, 10),
      Paint()
        ..color = const Color(0xFFFFFFFF).withValues(alpha: night ? .08 : .35),
    );
    // Sand and weed along the floor.
    final floor = Path()..moveTo(0, h);
    for (var x = 0.0; x <= w; x += w / 8) {
      floor.lineTo(x, h - 26 - 10 * math.sin(x / w * math.pi * 3 + seed));
    }
    floor
      ..lineTo(w, h)
      ..close();
    c.drawPath(
      floor,
      Paint()
        ..color = night ? const Color(0xFF0A2246) : const Color(0xFFF2E3BE),
    );
    final weed = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 7
      ..color = night ? const Color(0xFF1D5C6E) : const Color(0xFF6CC7A6);
    for (final fx in [.04, .08, .93, .97]) {
      final x = w * fx;
      final sway = math.sin(t * .8 + fx * 9) * 10;
      final path = Path()
        ..moveTo(x, h - 20)
        ..quadraticBezierTo(x - 24, h - 120, x + sway, h - 190 - fx * 40);
      c.drawPath(path, weed);
    }
    // Bubbles rising at the edges.
    for (var i = 0; i < 16; i++) {
      final left = i.isEven;
      final x = (left ? w * .03 : w * .88) + rnd.nextDouble() * w * .09;
      final speed = 18 + rnd.nextDouble() * 22;
      final y = h - ((t * speed + rnd.nextDouble() * h) % h);
      final r = 2.5 + rnd.nextDouble() * 5;
      c.drawCircle(
        Offset(x, y),
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0xFFFFFFFF).withValues(alpha: night ? .22 : .6),
      );
    }
    _vignette(
      c,
      s,
      night ? const Color(0xFF04112A) : const Color(0xFF5FB9D6),
      night ? .45 : .18,
    );
  }

  // Inside a cell or the body ---------------------------------------------------

  void _body(Canvas c, Size s, math.Random rnd) {
    final w = s.width, h = s.height;
    _fill(
      c,
      s,
      night
          ? const [Color(0xFF2A1250), Color(0xFF1F0E40), Color(0xFF170A31)]
          : const [Color(0xFFF7DDEB), Color(0xFFF3E4F6), Color(0xFFFBEFF4)],
      const [0, .5, 1],
    );
    // Soft cells and droplets drifting at the edges, out of focus.
    final tones = night
        ? const [Color(0xFF8E4FD6), Color(0xFFD65F9C), Color(0xFF5F6FD6)]
        : const [Color(0xFFE6A9CC), Color(0xFFC9B3F2), Color(0xFFF2B8B8)];
    for (var i = 0; i < 14; i++) {
      final edge = i % 4;
      final u = rnd.nextDouble(), v = rnd.nextDouble();
      final at = switch (edge) {
        0 => Offset(u * w, v * h * .16),
        1 => Offset(u * w, h - v * h * .16),
        2 => Offset(v * w * .12, u * h),
        _ => Offset(w - v * w * .12, u * h),
      };
      final r = 26 + rnd.nextDouble() * 60;
      final drift = Offset(
        Ambient.bob(t, amplitude: 8, period: 9, seed: i),
        Ambient.bob(t, amplitude: 6, period: 11, seed: i + 40),
      );
      final col = tones[i % tones.length];
      final center = at + drift;
      c.drawCircle(
        center,
        r,
        Paint()
          ..shader = ui.Gradient.radial(
            center,
            r,
            [
              col.withValues(alpha: night ? .1 : .18),
              col.withValues(alpha: night ? .22 : .32),
              col.withValues(alpha: 0),
            ],
            const [0, .8, 1],
          ),
      );
    }
    // Faint fibres crossing the corners.
    final fibre = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = (night ? const Color(0xFFB98CFF) : const Color(0xFFC77DAE))
          .withValues(alpha: .16);
    for (var i = 0; i < 4; i++) {
      final y0 = i < 2 ? h * (.05 + i * .06) : h * (.86 + (i - 2) * .06);
      final path = Path()
        ..moveTo(-20, y0)
        ..cubicTo(w * .25, y0 + 30, w * .55, y0 - 30, w + 20, y0 + 10);
      c.drawPath(path, fibre);
    }
    _vignette(
      c,
      s,
      night ? const Color(0xFF0E0520) : const Color(0xFFE8B6D2),
      night ? .5 : .3,
    );
  }

  // Lab bench -------------------------------------------------------------------

  void _lab(Canvas c, Size s, math.Random rnd) {
    final w = s.width, h = s.height;
    final top = math.min(horizon + 10, h - 60);
    _fill(
      c,
      s,
      night
          ? const [Color(0xFF232060), Color(0xFF1C1A52)]
          : const [Color(0xFFE4EEF8), Color(0xFFF2F6FB)],
    );
    // Wall tiles, fading towards the middle.
    final tile = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = (night ? const Color(0xFF3A3690) : const Color(0xFFC9D6E6))
          .withValues(alpha: .7);
    const size = 46.0;
    for (var y = 0.0; y < top; y += size) {
      for (
        var x = (y / size).floor().isEven ? 0.0 : -size / 2;
        x < w;
        x += size
      ) {
        c.drawRect(Rect.fromLTWH(x, y, size, size), tile);
      }
    }
    // A light over the bench.
    _glow(
      c,
      Offset(w / 2, -h * .05),
      w * .55,
      night ? const Color(0xFF6A66FF) : const Color(0xFFFFFFFF),
      night ? .22 : .8,
    );
    // The bench: a lit edge and a top fading into the front.
    c.drawRect(
      Rect.fromLTWH(0, top, w, h - top),
      Paint()
        ..shader = ui.Gradient.linear(Offset(0, top), Offset(0, h), [
          night ? const Color(0xFF2B2878) : const Color(0xFFD6DEE8),
          night ? const Color(0xFF15134A) : const Color(0xFFC2CCD8),
        ]),
    );
    c.drawRect(
      Rect.fromLTWH(0, top - 3, w, 6),
      Paint()
        ..color = night ? const Color(0xFF5652D6) : const Color(0xFFFFFFFF),
    );
    // A shelf of glassware silhouettes at both edges.
    final glass = Paint()
      ..color = (night ? const Color(0xFF6E6AE0) : const Color(0xFF9FB2CC))
          .withValues(alpha: night ? .35 : .5);
    void flask(double x, double base, double r) {
      final p = Path()
        ..moveTo(x - r * .25, base - r * 2.1)
        ..lineTo(x - r * .25, base - r * 1.3)
        ..lineTo(x - r, base)
        ..lineTo(x + r, base)
        ..lineTo(x + r * .25, base - r * 1.3)
        ..lineTo(x + r * .25, base - r * 2.1)
        ..close();
      c.drawPath(p, glass);
    }

    void tube(double x, double base, double r) {
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - r * .35, base - r * 2.2, r * .7, r * 2.2),
          Radius.circular(r * .35),
        ),
        glass,
      );
    }

    flask(w * .05, top - 3, 22);
    tube(w * .1, top - 3, 18);
    tube(w * .92, top - 3, 18);
    flask(w * .96, top - 3, 26);
    _vignette(
      c,
      s,
      night ? const Color(0xFF0C0B2C) : const Color(0xFFA9BCD3),
      night ? .45 : .2,
    );
  }

  // City --------------------------------------------------------------------------

  void _city(Canvas c, Size s, math.Random rnd) {
    final w = s.width, h = s.height;
    final ground = math.min(horizon + 20, h);
    _fill(
      c,
      s,
      night
          ? const [Color(0xFF2E2B86), Color(0xFF231F66), Color(0xFF1B1950)]
          : const [Color(0xFF9FD3FF), Color(0xFFD4ECFF), Color(0xFFFFF1DC)],
      const [0, .6, 1],
    );
    if (night) _starfield(c, s, rnd, count: 50, bottom: .5, alpha: .6);
    _glow(
      c,
      Offset(w * .5, ground),
      w * .6,
      night ? const Color(0xFF7C6BFF) : const Color(0xFFFFE6C2),
      night ? .25 : .5,
    );
    // Two rows of buildings, the far row paler.
    for (final (far, alpha) in [(true, .55), (false, 1.0)]) {
      final paint = Paint()
        ..color =
            (night
                    ? (far ? const Color(0xFF2C2880) : const Color(0xFF1D1A5A))
                    : (far ? const Color(0xFFBFD6EE) : const Color(0xFF9DB8D8)))
                .withValues(alpha: alpha);
      final windows = Paint()
        ..color = night ? const Color(0xFFFFD36B) : const Color(0xFFFFFFFF);
      var x = far ? -10.0 : 0.0;
      while (x < w) {
        final bw = 34 + rnd.nextDouble() * 50;
        // The middle stays low so content in front is calm.
        final mid = 1 - math.exp(-math.pow((x + bw / 2 - w / 2) / (w * .3), 2));
        final bh =
            (far ? 90 : 50) +
            rnd.nextDouble() * (far ? 140 : 120) * (.25 + .75 * mid);
        final r = Rect.fromLTWH(x, ground - bh, bw, bh);
        c.drawRect(r, paint);
        if (!far) {
          for (var wy = r.top + 10; wy < r.bottom - 12; wy += 16) {
            for (var wx = r.left + 7; wx < r.right - 9; wx += 12) {
              if (rnd.nextDouble() < (night ? .35 : .2)) {
                c.drawRect(
                  Rect.fromLTWH(wx, wy, 5, 7),
                  Paint()
                    ..color = windows.color.withValues(
                      alpha: night
                          ? .35 +
                                .4 *
                                    Ambient.twinkle(
                                      t,
                                      (wx * wy).round(),
                                      period: 9,
                                    )
                          : .55,
                    ),
                );
              }
            }
          }
        }
        x += bw + (far ? 4 : 8);
      }
    }
    c.drawRect(
      Rect.fromLTWH(0, ground, w, h - ground),
      Paint()
        ..color = night ? const Color(0xFF15134A) : const Color(0xFFB9C7D9),
    );
  }

  // Map table ---------------------------------------------------------------------

  void _map(Canvas c, Size s, math.Random rnd) {
    final w = s.width, h = s.height;
    _fill(
      c,
      s,
      night
          ? const [Color(0xFF1F2A5E), Color(0xFF19214F)]
          : const [Color(0xFFF4ECD6), Color(0xFFEFE3C6)],
    );
    // Sea and land: soft land masses at the edges, coast lines drawn twice.
    final land = night ? const Color(0xFF2A3A78) : const Color(0xFFE3D3A8);
    final coast = (night ? const Color(0xFF5C70C8) : const Color(0xFFB79E6A))
        .withValues(alpha: .6);
    for (var i = 0; i < 6; i++) {
      final corner = i % 4;
      final cx = corner.isEven ? -w * .05 : w * 1.05;
      final cy = corner < 2 ? -h * .05 : h * 1.05;
      final at = Offset(
        cx + (corner.isEven ? 1 : -1) * rnd.nextDouble() * w * .2,
        cy + (corner < 2 ? 1 : -1) * rnd.nextDouble() * h * .25,
      );
      final r = h * (.22 + rnd.nextDouble() * .18);
      final path = Path();
      for (var k = 0; k <= 24; k++) {
        final a = k / 24 * math.pi * 2;
        final rr =
            r * (1 + .18 * math.sin(a * 3 + i) + .08 * math.sin(a * 7 + i * 2));
        final q = at + Offset(math.cos(a) * rr, math.sin(a) * rr);
        k == 0 ? path.moveTo(q.dx, q.dy) : path.lineTo(q.dx, q.dy);
      }
      path.close();
      c.drawPath(path, Paint()..color = land);
      c.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = coast,
      );
    }
    // The grid of a chart.
    final grid = Paint()
      ..strokeWidth = 1
      ..color = (night ? const Color(0xFF7D8CE0) : const Color(0xFFB59F72))
          .withValues(alpha: .18);
    for (var x = w / 12; x < w; x += w / 12) {
      c.drawLine(Offset(x, 0), Offset(x, h), grid);
    }
    for (var y = h / 8; y < h; y += h / 8) {
      c.drawLine(Offset(0, y), Offset(w, y), grid);
    }
    // A compass rose in the bottom left corner.
    final rose = Offset(w * .07, h * .84);
    final rp = Paint()
      ..color = (night ? const Color(0xFFB9C2FF) : const Color(0xFF8C7444))
          .withValues(alpha: .45);
    for (var k = 0; k < 4; k++) {
      final a = k * math.pi / 2;
      final tip = rose + Offset(math.cos(a), math.sin(a)) * 30;
      final side = Offset(-math.sin(a), math.cos(a)) * 6;
      c.drawPath(
        Path()
          ..moveTo(tip.dx, tip.dy)
          ..lineTo(rose.dx + side.dx, rose.dy + side.dy)
          ..lineTo(rose.dx - side.dx, rose.dy - side.dy)
          ..close(),
        rp,
      );
    }
    c.drawCircle(
      rose,
      18,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = rp.color,
    );
    _vignette(
      c,
      s,
      night ? const Color(0xFF0B1030) : const Color(0xFFC9AE78),
      night ? .5 : .35,
    );
  }

  // Night sky ----------------------------------------------------------------------

  void _stars(Canvas c, Size s, math.Random rnd) {
    final w = s.width, h = s.height;
    final ground = math.min(horizon, h - 30);
    _fill(
      c,
      s,
      night
          ? const [Color(0xFF100D3A), Color(0xFF231C6E), Color(0xFF2E2B86)]
          : const [Color(0xFFB6C4FF), Color(0xFFE3D9FF), Color(0xFFFFE7E0)],
      const [0, .7, 1],
    );
    _starfield(
      c,
      s,
      rnd,
      count: night ? 160 : 30,
      bottom: .8,
      alpha: night ? 1 : .55,
    );
    // The moon, high in a corner, with its halo.
    // High in the right corner, above where a side panel starts.
    final moon = Offset(w * .93, h * .065);
    _glow(c, moon, 100, const Color(0xFFFFFFFF), night ? .16 : .4);
    c.drawCircle(
      moon,
      20,
      Paint()
        ..color = night ? const Color(0xFFF1EEFF) : const Color(0xFFFFFFFF),
    );
    c.drawCircle(
      moon + const Offset(6, -5),
      4,
      Paint()..color = const Color(0xFFCFC9F5).withValues(alpha: .6),
    );
    // A dark horizon with a soft glow above it.
    _glow(
      c,
      Offset(w / 2, ground),
      w * .5,
      night ? const Color(0xFF6A5BFF) : const Color(0xFFFFC9B0),
      night ? .2 : .45,
    );
    final hill = Path()..moveTo(0, h);
    for (var x = 0.0; x <= w; x += w / 10) {
      hill.lineTo(x, ground + 8 * math.sin(x / w * math.pi * 2 + seed));
    }
    hill
      ..lineTo(w, h)
      ..close();
    c.drawPath(
      hill,
      Paint()
        ..color = night ? const Color(0xFF110E3A) : const Color(0xFFB7AEE0),
    );
  }

  @override
  bool shouldRepaint(_SettingPainter old) =>
      old.t != t || old.p != p || old.name != name || old.horizon != horizon;
}
