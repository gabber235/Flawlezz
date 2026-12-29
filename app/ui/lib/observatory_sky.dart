part of 'observatory.dart';

/// Geometry shared by the landscape and the courier.
class SkyLayout {
  const SkyLayout(this.size);
  static const breakpoint = 740.0;
  final Size size;
  bool get wide => size.width >= breakpoint;
  double get unit => wide
      ? math.min(size.width / 1000, size.height / 530)
      : math.min(size.width / 560, .83);
  double get horizon => wide
      ? math.max(size.height * .765, size.height - 153 * unit)
      : size.height - 92 * unit;
  Offset get moon => Offset(
    size.width * (wide ? .292 : .52),
    horizon - (wide ? 142 : 92) * unit,
  );
}

/// The view at the end of the camera move, in the desk's coordinates.
abstract final class ObservatoryWindow {
  static const scale = .2;
  static const size = Size(1000, 620);
  static const horizon = 367.0;
  static const moon = Offset(320, 227);
  static const radius = 84.0;

  static void paint(Canvas canvas, bool dark, Animation<double> idle) {
    canvas.save();
    canvas.translate(22, 26);
    canvas.scale(scale);
    _Panorama(
      dark,
      idle,
      const AlwaysStoppedAnimation(0),
    )._landscape(canvas, size, true, horizon, moon, radius, 0);
    canvas.restore();
  }
}

/// The horizon stays clear of the form. On narrow screens the whole scene
/// moves below the controls, with the same sky continuing up behind them.
class ObservatorySky extends StatefulWidget {
  const ObservatorySky({required this.sent, required this.animate, super.key});
  final bool sent, animate;
  @override
  State<ObservatorySky> createState() => _ObservatorySkyState();
}

class _ObservatorySkyState extends State<ObservatorySky>
    with TickerProviderStateMixin {
  late final sky = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  );
  late final delivery = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1150),
    value: widget.sent ? 1 : 0,
  );

  void _sync() {
    if (!widget.animate || MediaQuery.disableAnimationsOf(context)) {
      sky.stop();
      delivery.value = widget.sent ? 1 : 0;
      return;
    }
    if (!sky.isAnimating) sky.repeat();
    if (widget.sent) {
      delivery.forward();
    } else {
      delivery.reverse();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(ObservatorySky oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.sent != oldWidget.sent || widget.animate != oldWidget.animate) {
      _sync();
    }
  }

  @override
  void dispose() {
    sky.dispose();
    delivery.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        painter: _Panorama(
          Study.of(context).dark,
          sky,
          delivery,
          entry: EntryFlight.of(context),
        ),
      ),
    ),
  );
}

class _Panorama extends CustomPainter {
  _Panorama(this.dark, this.sky, this.delivery, {this.entry, this.home = false})
    : super(repaint: Listenable.merge([sky, delivery]));

  final bool dark, home;
  final EntryFlight? entry;
  final Animation<double> sky, delivery;
  double get phase => sky.value * math.pi * 2;
  double get flight => Curves.easeInOutCubic.transform(delivery.value);
  Color shade(int day, int night) => Color(dark ? night : day);
  Color get pine => shade(0xff26716d, 0xff303467);
  Color get deep => shade(0xff124651, 0xff191936);
  Color get light => shade(0xfffff8cd, 0xffffe6af);
  Color get stars => shade(0xfffffcdf, 0xffffe4bc);
  Paint fill(Color color) => Paint()..color = color;

  @override
  void paint(Canvas c, Size size) {
    if (size.isEmpty) return;
    c.clipRect(Offset.zero & size);
    final layout = SkyLayout(size);
    final trip = entry;
    final inside = trip != null && trip.indoors && trip.bounds != null;
    final time = trip?.time ?? 0;
    final away = trip == null
        ? 0.0
        : (inside
                  ? const Interval(.63, .73, curve: Curves.easeInOut)
                  : const Interval(.52, .81, curve: Curves.easeInOut))
              .transform(time);
    final sweep = home
        ? 1.0
        : inside
        ? 0.0
        : const Interval(.04, .59, curve: Curves.easeInOut).transform(time);
    if (away < 1) {
      c.save();
      if (inside) {
        final u = trip.unit(size);
        final aperture = Rect.fromCenter(
          center: trip.center(size),
          width: 85 * u,
          height: 119 * u,
        );
        c.clipRRect(
          RRect.fromRectAndCorners(
            aperture,
            topLeft: Radius.circular(42.5 * u),
            topRight: Radius.circular(42.5 * u),
          ),
        );
      }
      if (away > 0) {
        c.saveLayer(null, fill(Colors.white.withValues(alpha: 1 - away)));
      }
      if (inside) {
        // Keep the entire view in register with the arch, including the
        // observatory and its reflection, as the camera crosses the sill.
        final blend = const Interval(
          .34,
          .63,
          curve: Curves.easeInOut,
        ).transform(time);
        final windowUnit = trip.unit(size);
        final origin =
            (trip.center(size) - const Offset(45, 62) * windowUnit) * blend;
        final unit =
            layout.unit * (1 - blend) +
            ObservatoryWindow.scale * windowUnit * blend;
        c.translate(origin.dx, origin.dy);
        c.scale(unit);
        final frame = Size.lerp(
          size,
          ObservatoryWindow.size * (ObservatoryWindow.scale * windowUnit),
          blend,
        )!;
        final moon = Offset.lerp(
          layout.moon,
          ObservatoryWindow.moon * (ObservatoryWindow.scale * windowUnit),
          blend,
        )!;
        final horizon =
            layout.horizon * (1 - blend) +
            ObservatoryWindow.horizon *
                ObservatoryWindow.scale *
                windowUnit *
                blend;
        final radius =
            (layout.wide ? 108 : 78) * layout.unit * (1 - blend) +
            ObservatoryWindow.radius *
                ObservatoryWindow.scale *
                windowUnit *
                blend;
        _landscape(
          c,
          frame / unit,
          layout.wide,
          horizon / unit,
          moon / unit,
          radius / unit,
          0,
          framing: blend,
        );
      } else {
        final unit = layout.unit * (1 - .39 * sweep);
        final moon = Offset.lerp(
          layout.moon,
          Offset(
            size.width * (layout.wide ? .18 : .32),
            size.height - unit * 167,
          ),
          sweep,
        )!;
        final horizon =
            layout.horizon + (size.height - unit * 78 - layout.horizon) * sweep;
        final radius = (layout.wide ? 108 : 78) * (1 - .29 * sweep);
        c.scale(unit);
        _landscape(
          c,
          size / unit,
          layout.wide,
          horizon / unit,
          moon / unit,
          radius,
          sweep,
        );
      }
      if (away > 0) c.restore();
      c.restore();
    }
    if (!home && (trip == null || trip.land < 1)) {
      c.scale(layout.unit);
      _courier(c, layout);
    }
  }

  void _landscape(
    Canvas c,
    Size size,
    bool wide,
    double horizon,
    Offset glow,
    double radius,
    double sweep, {
    double framing = 0,
  }) {
    final w = size.width, h = size.height;
    final landscape = wide ? 1.0 : framing;
    final x = glow.dx;
    final bounds = Rect.fromLTWH(0, 0, w, h);
    final top = shade(0xffffedd4, 0xff211831);
    final base = shade(0xffffd4ac, 0xff44346a);
    c.drawRect(
      bounds,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, base],
        ).createShader(bounds),
    );
    final haze = Rect.fromCircle(
      center: Offset(x, horizon - 26),
      radius: wide ? w * .49 : 435,
    );
    c.drawRect(
      bounds,
      Paint()
        ..shader = RadialGradient(
          colors: [
            shade(0xffffd06a, 0xfffd9686),
            shade(0xfffdad82, 0xff945987),
            shade(0xb3ffd4a2, 0x9049489a),
            base.withValues(alpha: 0),
          ],
          stops: const [0, .34, .65, 1],
        ).createShader(haze),
    );
    _starlight(c, w, horizon, glow, radius, wide, sweep);
    final random = math.Random(24);
    for (final extra in [51.0, 28.0, 12.0]) {
      c.drawCircle(
        glow,
        radius + extra + 2 * math.sin(phase * 3 + extra * .03),
        fill(light.withValues(alpha: .085)),
      );
    }
    c.drawCircle(glow, radius, fill(light));
    if (dark) {
      for (final (dx, dy, r) in [
        (-.39, -.45, .105),
        (-.21, -.57, .05),
        (.48, .04, .16),
        (.3, .2, .06),
        (-.7, .1, .047),
      ]) {
        c.drawCircle(
          glow + Offset(dx, dy) * radius,
          r * radius,
          fill(const Color(0xffffd599)),
        );
      }
    }
    for (final (dx, dy, length) in [
      (-1.22, -.1, 83.0),
      (.97, .23, 68.0),
      (-.52, .47, 53.0),
      (1.62, -.51, 33.0),
    ]) {
      _cloud(
        c,
        glow +
            Offset(dx, dy) * radius +
            Offset(
              (home ? 24 : 14) * math.sin(phase * (home ? 3 : 2) + dx),
              home ? 3 * math.sin(phase * 4 + dy * 6) : 0,
            ),
        length,
      );
    }

    // Peaks and the warm side of each fold sit behind the nearer blue ridge.
    final span = w * (1 - .45 * landscape) * (1 - .34 * sweep);
    final peakHeight = .7 + .3 * landscape;
    c.save();
    c.translate(0, horizon);
    final peaks = Path()..moveTo(0, 0);
    for (final (a, b) in [
      (0.0, -143.0),
      (.19, -92.0),
      (.31, -129.0),
      (.54, -49.0),
      (.73, -113.0),
      (.87, -61.0),
      (1.0, 14.0),
    ]) {
      peaks.lineTo(span * a, b * peakHeight);
    }
    c.drawPath(
      peaks
        ..lineTo(0, 16)
        ..close(),
      fill(shade(0xffd78272, 0xff885c90)),
    );
    final face = fill(shade(0xffffa773, 0xffbb7496));
    c.drawPath(
      Path()
        ..moveTo(span * .31, -129 * peakHeight)
        ..lineTo(span * .54, -49 * peakHeight)
        ..lineTo(span * .38, -42)
        ..close(),
      face,
    );
    c.drawPath(
      Path()
        ..moveTo(span * .73, -113 * peakHeight)
        ..lineTo(span * .54, -49 * peakHeight)
        ..lineTo(span * .69, -35)
        ..close(),
      face,
    );
    final ridge = shade(0xff568e92, 0xff514989);
    c.drawPath(
      Path()
        ..moveTo(0, -86)
        ..cubicTo(span * .31, -158, span * .3, 30, span * .64, -39)
        ..quadraticBezierTo(span * .84, -90, span, 10)
        ..lineTo(0, 10)
        ..close(),
      fill(ridge),
    );
    if (wide) {
      // The far shore continues around the room, below the form.
      c.drawPath(
        Path()
          ..moveTo(x + 94, 4)
          ..cubicTo(w * .59, -27, w * .71, 24, w * .88, -13)
          ..lineTo(w * .94, -37)
          ..lineTo(w * .96, -26)
          ..lineTo(w, -51)
          ..lineTo(w, 7)
          ..close(),
        fill(ridge),
      );
    }
    final lake = Rect.fromLTWH(0, 0, w, h - horizon);
    c.drawRect(
      lake,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            shade(0xff92dace, 0xff8069ab),
            shade(0xff398a90, 0xff353976),
          ],
        ).createShader(lake),
    );
    for (var i = 0; i < 76; i++) {
      final depth = random.nextDouble();
      final dx = i % 3 == 0
          ? random.nextDouble() * span
          : x + (random.nextDouble() - .5) * (69 + 110 * depth);
      final len = 3 + random.nextDouble() * 34;
      final wave = math.sin(phase * (home ? 8 : 4) + i);
      final shimmer = home ? math.sin(phase * 12 + depth * 20) : 0;
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(dx + wave * 5, depth * (h - horizon)),
            width: len * (1 + .19 * wave),
            height: i % 3 == 0 ? 1.5 : 2.6,
          ),
          const Radius.circular(2),
        ),
        fill(
          (i % 3 == 0 ? stars : light).withValues(
            alpha: (i % 3 == 0 ? .33 : .79) + .16 * shimmer,
          ),
        ),
      );
    }
    final domeX = span * .195;
    _dome(
      c,
      Offset(domeX, -63),
      -1.55 - .43 * landscape,
      dark,
      deep,
      light,
      ridge,
    );
    c.drawPath(
      Path()
        ..moveTo(0, -76)
        ..cubicTo(domeX, -41, domeX + 12, -87, span * .42, 16)
        ..lineTo(0, 16)
        ..close(),
      fill(pine),
    );
    for (var i = 0; i < 16; i++) {
      _pine(c, i * domeX * .04, -53, 22 + random.nextDouble() * 68, pine);
    }
    // A low sweep across the right leaves an uninterrupted stretch of sky
    // above it, including behind validation errors and the resend action.
    final bank = 50 * landscape - 27;
    c.drawPath(
      Path()
        ..moveTo(x - 9, 87)
        ..cubicTo(x + 146, -37, w * .7, bank + 52, w, bank - 30)
        ..lineTo(w, h)
        ..lineTo(x - 9, h)
        ..close(),
      fill(pine),
    );
    for (var i = 0; i < 34; i++) {
      final u = i / 33;
      _pine(
        c,
        w - u * (w - x - 128),
        bank + 44 * math.sin(u * math.pi) + 4,
        12 + random.nextDouble() * 31,
        pine,
      );
    }
    c.drawPath(
      Path()
        ..moveTo(0, -18)
        ..cubicTo(x * .6, 5, x * .51, 92, x + 64, 69)
        ..cubicTo(x + 196, 57, w * .74, bank + 65, w, bank + 2)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close(),
      fill(deep),
    );
    for (var i = 0; i < 18; i++) {
      final u = i / 18;
      _pine(
        c,
        u * x * .65,
        u * 90 + 5,
        (1 - u) * (75 + random.nextDouble() * 95) + 8,
        deep,
      );
      _pine(
        c,
        w - u * w * .24,
        bank + 16 + u * 63,
        (1 - u) * (wide ? 78 : 94) * random.nextDouble() + 12,
        deep,
      );
    }
    // Tiny three-petal wildflowers on the near bank, stirred by the breeze.
    for (var i = 0; i < 66; i++) {
      final end = i % 4 < 2 ? 1 : -1;
      final reach = random.nextDouble();
      final px = end == 1 ? w * .3 * reach : w - w * .34 * reach;
      final py = h - horizon + random.nextDouble() * 6;
      final stem = (1 - reach) * random.nextDouble() * 37 + 8;
      final sway = home
          ? stem * .12 * math.sin(phase * 9 + px * .021) +
                1.2 * math.sin(phase * 15 + px * .03)
          : 2 * math.sin(phase * 4 + px * .025);
      final tip = Offset(px + stem * .23 + sway, py - stem);
      final ink = fill(Color.lerp(deep, ridge, .65)!);
      c.drawLine(Offset(px, py), tip, ink..strokeWidth = 1.6);
      if (i % 3 == 0) {
        c.drawCircle(
          tip,
          2.4,
          fill(i % 8 == 0 ? light : const Color(0xfff69d7a)),
        );
        c.drawCircle(tip + const Offset(3, 1), 2, fill(light));
      } else {
        c.drawOval(Rect.fromCenter(center: tip, width: 3, height: 6), ink);
      }
    }
    // A few motes rise from each bank. Keep the centre clear for reading.
    if (home && wide) {
      for (var i = 0; i < 14; i++) {
        final t = (sky.value * (4 + i % 3) + i * .381966) % 1;
        final edge = w * (.025 + .14 * ((i * .71) % 1));
        final position = Offset(
          (i.isEven ? edge : w - edge) + 15 * math.sin(t * 7 + i),
          h - horizon - 14 - t * (100 + 28 * (i % 4)),
        );
        final strength = math.pow(math.sin(t * math.pi), 2).toDouble();
        c.drawCircle(position, 5, fill(light.withValues(alpha: .1 * strength)));
        c.drawCircle(
          position,
          1.7,
          fill(light.withValues(alpha: .88 * strength)),
        );
      }
    }
    for (var i = 0; i < 56; i++) {
      final px = random.nextDouble() * w;
      final py = (h - horizon) * (1 - random.nextDouble() * .24);
      final blink = .5 + .5 * math.sin(i + phase * 5);
      c.drawCircle(
        Offset(px, py + 3 * blink),
        .8 + blink,
        fill((i % 4 == 0 ? light : ridge).withValues(alpha: .42 + .45 * blink)),
      );
    }
    c.restore();
  }

  void _starlight(
    Canvas c,
    double w,
    double horizon,
    Offset moon,
    double radius,
    bool wide,
    double sweep,
  ) {
    final random = math.Random(94);
    for (var i = 0; i < 155; i++) {
      final x = random.nextDouble() * w, y = random.nextDouble() * horizon;
      if ((wide && x > w * .52 && x < w * .96 && y > horizon * .12) ||
          (!wide && y < horizon - 246 && x > 22 && x < w - 22)) {
        continue;
      }
      if ((Offset(x, y) - moon).distance < radius + 10) continue;
      final blink = (math.sin(phase * (3 + i % 6) + i) + 1) / 2;
      final quiet = y < 94 || (x - w / 2).abs() < w * .30;
      final ink = fill(
        stars.withValues(alpha: (.24 + blink * .7) * (quiet ? 1 - sweep : 1)),
      );
      final r = i % 8 == 0 ? 2.5 + blink * 3 : .65 + blink * .85;
      if (i % 8 != 0) {
        c.drawCircle(Offset(x, y), r, ink);
      } else {
        c.drawPath(
          Path()
            ..moveTo(x, y - r * 1.35)
            ..quadraticBezierTo(x, y, x + r, y)
            ..quadraticBezierTo(x, y, x, y + r * 1.35)
            ..quadraticBezierTo(x, y, x - r, y)
            ..quadraticBezierTo(x, y, x, y - r * 1.35),
          ink,
        );
      }
    }
  }

  void _cloud(Canvas c, Offset at, double width) {
    c.save();
    c.translate(at.dx, at.dy);
    c.scale(width / 80);
    final paint = fill(shade(0xccfff5d5, 0x61ffced0));
    c.drawPath(
      Path()
        ..moveTo(-80, 0)
        ..quadraticBezierTo(-68, -8, -42, -6)
        ..cubicTo(-29, -32, 7, -34, 22, -9)
        ..quadraticBezierTo(50, -11, 80, 0)
        ..close(),
      paint,
    );
    c.drawRRect(
      RRect.fromLTRBR(-47, 5, 21, 8, const Radius.circular(2)),
      paint,
    );
    c.restore();
  }

  void _pine(Canvas c, double x, double y, double h, Color color) {
    final path = Path()..moveTo(x, y - h);
    for (final side in [-1, 1]) {
      for (var i = 0; i < 3; i++) {
        final tier = side == 1 ? 2 - i : i;
        final base = y - h * (.44 - tier * .22);
        final dx = side * h * (.116 + .035 * tier);
        if (side == 1 && i > 0) path.lineTo(x + dx * .5, base - h * .03);
        path.lineTo(x + dx, base);
        if (side == -1 && i < 2) path.lineTo(x + dx * .5, base - h * .03);
      }
    }
    c.drawPath(path..close(), fill(color));
  }

  void _courier(Canvas c, SkyLayout layout) {
    final wide = layout.wide;
    final span = layout.size.width / layout.unit * (wide ? .55 : 1);
    final arc = math.sin(math.pi * flight);
    final reach = span * .57;
    final y = layout.moon.dy / layout.unit - (wide ? 108 * 1.57 : 78 * 1.45);
    final trip = entry;
    final time = trip?.time ?? 0;
    final trailOpacity = 1 - const Interval(0, .22).transform(time);
    final stroke =
        fill(
            shade(0xff8c5553, 0xffffda9c).withValues(alpha: .73 * trailOpacity),
          )
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.65
          ..strokeCap = StrokeCap.round;
    // The entire stitched line follows one transform. The flight leads
    // and the breeze reaches the trail about a sixth of a second later.
    final move = Offset(span * .225 * flight, 18 * flight - 26 * arc);
    if (trailOpacity > 0) {
      final lag = phase - .045;
      final follow =
          move + Offset(7 * math.sin(2 * lag), 5.5 * math.sin(6 * lag));
      c.save();
      c.translate(reach + follow.dx, y + follow.dy);
      c.rotate(.013 * math.sin(6 * lag) - .022 * arc);
      final trail = Path()
        ..moveTo(-span, 38)
        ..cubicTo(-reach * 1.4, 38, -reach * 1.12, 90, -reach, 38)
        ..cubicTo(-reach * .77, -61, -reach * .36, 37, -reach * .56, 45)
        ..cubicTo(-reach * .68, 48, -reach * .40, -61, -24, -1);
      final metric = trail.computeMetrics().first;
      for (double d = 0; d < metric.length; d += 9) {
        c.drawPath(metric.extractPath(d, d + 3), stroke);
      }
      c.restore();
    }
    var position =
        Offset(reach + math.sin(phase * 2) * 8, y + math.sin(phase * 6) * 7) +
        move;
    var side = wide ? 99.0 : 82.0;
    var pitch =
        -.08 +
        .085 * math.sin(phase * 5) -
        .25 * math.sin(flight * math.pi * 2);
    final landing = trip?.bounds;
    if (trip != null && landing != null) {
      final sweep = const Interval(
        .05,
        .92,
        curve: Curves.easeInOut,
      ).transform(time);
      final unit = layout.unit;
      final target = trip.indoors
          ? landing.topLeft +
                EntryFlight.deskOrigin(landing.size) +
                const Offset(153, 43) * EntryFlight.deskScale(landing.size)
          : landing.center;
      final width = trip.indoors
          ? 58 * EntryFlight.deskScale(landing.size)
          : landing.width;
      final bank = math.sin(sweep * math.pi);
      if (trip.returning) {
        // Dive toward the opening, then climb into a broad turn over the
        // lake. This route carries no envelope back to the email form.
        final out = 1 - time;
        final dive = const Interval(
          .1,
          .42,
          curve: Curves.easeInOut,
        ).transform(out);
        final climb = const Interval(
          .35,
          .91,
          curve: Curves.easeInOut,
        ).transform(out);
        final sill = trip.center(layout.size) / unit;
        final lift = math.sin(climb * math.pi);
        position =
            Offset.lerp(
              Offset.lerp(target / unit, sill, dive),
              position,
              climb,
            )! +
            Offset(-55 * lift, 23 * math.sin(dive * math.pi) - 44 * lift);
        pitch += .28 * math.sin(out * math.pi * 2);
      } else if (trip.indoors) {
        final through = const Interval(
          .1,
          .52,
          curve: Curves.easeInOut,
        ).transform(time);
        final across = const Interval(
          .4,
          .91,
          curve: Curves.easeInOut,
        ).transform(time);
        final sill = trip.center(layout.size) / unit;
        position =
            Offset.lerp(
              Offset.lerp(position, sill, through),
              target / unit,
              across,
            )! +
            Offset(16 * bank, -43 * math.sin(across * math.pi));
      } else {
        position =
            Offset.lerp(position, target / unit, sweep)! +
            Offset(82 * math.sin(sweep * math.pi * 2) * bank, -75 * bank);
      }
      side += (width / unit - side) * sweep + (trip.indoors ? 48 : 25) * bank;
      pitch += .32 * math.sin(2 * sweep * math.pi);
    }
    c.save();
    if (trip != null && trip.land > 0) {
      c.saveLayer(null, fill(Colors.white.withValues(alpha: 1 - trip.land)));
    }
    c.translate(position.dx, position.dy);
    var yaw = 0.0;
    if (trip?.returning == true) {
      final turn = const Interval(
        .43,
        .64,
        curve: Curves.easeInOut,
      ).transform(1 - time);
      final turnOut = const Interval(
        .13,
        .25,
        curve: Curves.easeInOut,
      ).transform(1 - time);
      yaw = (turnOut - turn) * math.pi;
    }
    c.rotate(pitch);
    final letter = flight * (1 - const Interval(0, .24).transform(time));
    if (letter > 0) {
      c.save();
      c.translate(1, 33);
      c.scale(Curves.easeOutBack.transform(letter));
      c.rotate(.14 + .1 * math.sin(phase * 7));
      c.drawRRect(
        RRect.fromLTRBR(-22, -13, 22, 13, const Radius.circular(3)),
        fill(const Color(0xffffefce)),
      );
      c.drawPath(
        Path()
          ..moveTo(-21, -12)
          ..lineTo(0, 3)
          ..lineTo(21, -12),
        stroke..color = const Color(0xffce8354),
      );
      c.drawCircle(Offset.zero, 4, fill(const Color(0xffdd6543)));
      c.restore();
    }
    final beat =
        .5 * math.sin(phase * 29) + .22 * math.sin(phase * 21) + arc * .32;

    c.translate(-side * .48, -side * .54);
    _Bird(beat, yaw).paint(c, Size.square(side));
    if (trip != null && trip.land > 0) c.restore();
    c.restore();
  }

  @override
  bool shouldRepaint(_Panorama old) =>
      old.dark != dark ||
      old.sky != sky ||
      old.delivery != delivery ||
      old.entry != entry ||
      old.home != home;
}

/// The lake settles below the writing area. The tutor stays in the foreground
/// while the hills recede behind longer conversations.
class TutorSky extends StatefulWidget {
  const TutorSky({
    required this.child,
    required this.reading,
    this.drift = false,
    super.key,
  });
  final Widget child;
  final bool reading;

  /// The sky can drift while browsing. Lessons keep the backdrop still.
  final bool drift;
  @override
  State<TutorSky> createState() => _TutorSkyState();
}

class _TutorSkyState extends State<TutorSky>
    with SingleTickerProviderStateMixin {
  // The moon stays fixed. Clouds drift over 24 seconds, the lake over 9,
  // and individual stars have their own slower pulses.
  late final sky = AnimationController(
    vsync: this,
    value: .16,
    duration: const Duration(seconds: 72),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(TutorSky oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.drift != oldWidget.drift) _sync();
  }

  void _sync() {
    if (!widget.drift || MediaQuery.disableAnimationsOf(context)) {
      sky.stop();
    } else if (!sky.isAnimating) {
      sky.repeat();
    }
  }

  @override
  void dispose() {
    sky.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    final trip = EntryFlight.of(context);
    final settle = trip == null
        ? 1.0
        : const Interval(
            .48,
            .93,
            curve: Curves.easeOutCubic,
          ).transform(trip.time);
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(
            painter: _Panorama(
              study.dark,
              sky,
              const AlwaysStoppedAnimation(0),
              home: true,
            ),
          ),
        ),
        AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 450),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                for (final alpha in [.29, .64, .64, .43])
                  (study.dark ? const Color(0xff201a33) : study.paper)
                      .withValues(alpha: widget.reading ? alpha : 0),
              ],
              stops: const [0, .28, .74, 1],
            ),
          ),
        ),
        Transform.translate(
          offset: Offset(0, 30 * (1 - settle)),
          child: SafeArea(child: widget.child),
        ),
      ],
    );
  }
}

/// At the start of a page the bird settles once, then leaves the page
/// still for reading. It never participates in the sign-in flight.
class LessonBird extends StatelessWidget {
  const LessonBird({super.key, required this.size});
  final double size;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: still ? 1 : 0, end: 1),
          duration: still ? Duration.zero : const Duration(milliseconds: 1750),
          curve: Curves.easeOutQuad,
          builder: (context, t, _) => Transform.translate(
            offset: Offset(-12 * (1 - t), -5 * math.sin(math.pi * t)),
            child: CustomPaint(
              size: Size.square(size),
              painter: _Companion(
                AlwaysStoppedAnimation(t * .17),
                Study.of(context),
                1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class TutorBird extends StatefulWidget {
  const TutorBird({super.key, required this.size});
  final double size;
  @override
  State<TutorBird> createState() => _TutorBirdState();
}

class _TutorBirdState extends State<TutorBird>
    with SingleTickerProviderStateMixin {
  late final breeze = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      breeze.reset();
    } else if (!breeze.isAnimating) {
      breeze.repeat();
    }
  }

  @override
  void dispose() {
    breeze.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final flight = EntryFlight.of(context);
    return Center(
      child: RepaintBoundary(
        key: flight?.target,
        child: CustomPaint(
          size: Size.square(widget.size),
          painter: _Companion(breeze, Study.of(context), flight?.land ?? 1),
        ),
      ),
    );
  }
}

class _Companion extends CustomPainter {
  _Companion(this.breeze, this.study, this.land) : super(repaint: breeze);
  final Animation<double> breeze;
  final Study study;
  final double land;
  @override
  void paint(Canvas canvas, Size size) {
    if (land == 0) return;
    final phase = breeze.value * math.pi * 2;
    canvas.save();
    if (land < 1) {
      canvas.saveLayer(
        null,
        Paint()..color = Colors.white.withValues(alpha: land),
      );
    }
    canvas.scale(size.width / 100);
    final gleam = study.dark
        ? const Color(0xffffd990)
        : const Color(0xffc67430);
    for (final (x, y, r) in const [
      (-20.0, 41.0, 4.0),
      (5.0, 19.0, 2.0),
      (95.0, 72.0, 3.0),
      (118.0, 32.0, 4.5),
      (78.0, 3.0, 2.8),
      (-6.0, 80.0, 2.0),
    ]) {
      final ray = r * (.82 + .36 * math.sin(phase * 4 + x));
      canvas.drawPath(
        Path()
          ..moveTo(x, y - ray * 1.6)
          ..quadraticBezierTo(x, y, x + ray, y)
          ..quadraticBezierTo(x, y, x, y + ray * 1.6)
          ..quadraticBezierTo(x, y, x - ray, y)
          ..quadraticBezierTo(x, y, x, y - ray * 1.6),
        Paint()..color = gleam,
      );
    }
    canvas.translate(
      50 + 2 * math.sin(phase * 2),
      52 + 4 * math.sin(phase * 3),
    );
    canvas.rotate(-.08 + .07 * math.sin(phase * 2));
    canvas.translate(-48, -54);
    _Bird(
      .48 * math.sin(phase * 14) + .18 * math.sin(phase * 11),
    ).paint(canvas, const Size.square(100));
    if (land < 1) canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Companion old) =>
      old.land != land || old.study.dark != study.dark || old.breeze != breeze;
}
