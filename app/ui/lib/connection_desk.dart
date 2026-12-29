part of 'connection.dart';

Color _wall(Study study) => study.dark
    ? const Color(0xff372c58)
    : Color.lerp(study.paper, study.gold, .24)!;

/// A painted room without controls or account data for the outward flight.
class ConnectionFarewell extends StatelessWidget {
  const ConnectionFarewell({required this.desk, required this.lit, super.key});
  final Rect desk;
  final bool lit;

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final top = wide
        ? math.min(24.0 + MediaQuery.paddingOf(context).top, desk.top)
        : desk.top;
    return ColoredBox(
      color: study.paper,
      child: Stack(
        children: [
          Positioned.fromRect(
            rect: Rect.fromLTRB(desk.left, top, desk.right, desk.bottom),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(wide ? 36 : 24),
              child: ColoredBox(
                color: _wall(study),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: SizedBox.fromSize(
                    size: desk.size,
                    child: _Desk(
                      study: study,
                      connected: lit,
                      trial: false,
                      invite: false,
                      provider: Provider.anthropic,
                      frameWidth: null,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The bird delivers the invite. Only a saved connection lights the lamp.
class _Desk extends StatefulWidget {
  const _Desk({
    required this.study,
    required this.connected,
    required this.trial,
    required this.invite,
    required this.provider,
    required this.frameWidth,
  });
  final double? frameWidth;
  final Study study;
  final bool connected, trial, invite;
  final Provider provider;

  @override
  State<_Desk> createState() => _DeskState();
}

class _DeskState extends State<_Desk> with TickerProviderStateMixin {
  static const _connectTime = Duration(milliseconds: 1350);
  // An invite can arrive when a saved key already powers the lamp.
  late final delivery = AnimationController(
    vsync: this,
    duration: _connectTime,
    value: 1,
  );
  late final flutter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3400),
  );
  late final idle = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  );

  void _stir() {
    if (idle.isAnimating && !flutter.isAnimating) flutter.forward(from: 0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      idle.reset();
      flutter.reset();
      delivery.value = 1;
    } else if (!idle.isAnimating) {
      idle.repeat();
      _stir();
    }
  }

  @override
  void didUpdateWidget(_Desk oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.invite && widget.trial && idle.isAnimating) {
      delivery.forward(from: 0);
    }
    if (widget.provider != oldWidget.provider ||
        widget.invite != oldWidget.invite) {
      _stir();
    }
  }

  @override
  void dispose() {
    delivery.dispose();
    idle.dispose();
    flutter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final arrival = EntryFlight.of(context);
    return MouseRegion(
      onEnter: (_) => _stir(),
      child: RepaintBoundary(
        key: arrival?.returning == true ? null : EntryFlight.deskKey(context),
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: widget.connected ? 1 : 0),
          duration: still ? Duration.zero : _connectTime,
          builder: (context, power, _) => TweenAnimationBuilder<double>(
            tween: Tween(end: widget.invite ? 1 : 0),
            duration: still ? Duration.zero : const Duration(milliseconds: 850),
            curve: Curves.easeInOutCubic,
            builder: (context, mail, _) => CustomPaint(
              painter: _DeskPainter(
                widget.study,
                power,
                mail,
                flutter,
                idle,
                widget.trial ? delivery : null,
                widget.frameWidth,
                arrival?.time ?? 1,
              ),
              size: Size.infinite,
            ),
          ),
        ),
      ),
    );
  }
}

class _DeskPainter extends CustomPainter {
  _DeskPainter(
    this.study,
    this.t,
    this.mail,
    this.flutter,
    this.idle,
    this.delivery,
    this.frameWidth,
    this.arrival,
  ) : dark = study.dark,
      paper = study.paper,
      accent = study.accent,
      super(repaint: Listenable.merge([flutter, idle, delivery]));
  final Study study;
  final double t, mail, arrival;
  final Animation<double> flutter, idle;
  final Animation<double>? delivery;
  final double? frameWidth;
  // Each movement completes a whole number of cycles so the loop joins
  // smoothly. The bird, lamp and clouds keep different rhythms.
  double get breeze => idle.value * 2 * math.pi;
  double get phase => flutter.value * math.pi * 2;
  double get lift => (1 - math.cos(phase)) / 2;
  double get flight => math.sin(mail * math.pi);
  final bool dark;
  final Color paper, accent;

  static const _deskLine = 190.0;

  Color get _coral => dark ? const Color(0xffe58f7e) : const Color(0xffe2745f);

  Color _mix(Color a, Color b, double amount) => Color.lerp(a, b, amount)!;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.clipRect(Offset.zero & size);
    final plug = const Interval(.08, .53, curve: Curves.easeInOut).transform(t);
    final light = const Interval(.53, .78, curve: Curves.easeOut).transform(t);
    final nod = const Interval(.5, .88).transform(t);
    final tilt =
        .38 -
        (1 - light) *
            (.16 * mail +
                .12 * lift +
                .24 * flight +
                .045 * math.sin(breeze * 2 + .6)) +
        .18 * math.sin(nod * 2 * math.pi) * (1 - nod);

    final wall = _wall(study);
    final bounds = Offset.zero & size;
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            wall,
            dark ? const Color(0xff594073) : const Color(0xffffb980),
          ],
        ).createShader(bounds),
    );

    // Drawn in a 340 by 222 frame that stands on the bottom edge.
    final width = frameWidth ?? size.width;
    final spread = ((size.width - width) / width).clamp(0.0, 1.0);
    final scale = EntryFlight.deskScale(Size(width, size.height));
    final tall = size.height - 222 * scale;
    canvas.save();
    canvas.translate((width - 340 * scale) / 2 + 20 * spread, tall * .62);
    canvas.scale(scale);
    final side = size.width / scale;
    final edge = lerpDouble(width / scale, 354, spread)!;
    final bottom = _deskLine + side + tall;
    final desk = RRect.fromRectAndCorners(
      Rect.fromLTRB(-side, _deskLine, edge, bottom),
      topRight: Radius.circular(9 * spread),
    );
    final wood = dark
        ? const Color(0xff241b3a)
        : _mix(study.paper, study.ink, .82);

    _window(canvas);
    _socket(canvas);
    canvas.drawRRect(desk, Paint()..color = wood);
    if (spread > 0) {
      final front = Paint()
        ..color = _mix(
          wood,
          study.ink,
          dark ? .075 : .22,
        ).withValues(alpha: spread);
      for (final x in [60.0, 248.0]) {
        canvas.drawRRect(
          RRect.fromLTRBR(x - 88, 212, x + 88, 268, const Radius.circular(6)),
          front,
        );
        canvas.drawRRect(
          RRect.fromLTRBR(x - 19, 227, x + 19, 232, const Radius.circular(3)),
          Paint()..color = study.gold.withValues(alpha: .64 * spread),
        );
      }
    }
    canvas.drawOval(
      const Rect.fromLTRB(87, 182, 276, 198),
      Paint()..color = Colors.black.withValues(alpha: .21),
    );
    if (light > 0) _beam(canvas, light, tilt);
    _book(canvas, light);
    _cord(canvas, plug);
    _lamp(canvas, light, tilt);
    final landed = const Interval(
      .81,
      .98,
      curve: Curves.easeInOut,
    ).transform(arrival);
    if (landed > 0) {
      if (landed < 1) {
        canvas.saveLayer(
          null,
          Paint()..color = Colors.white.withValues(alpha: landed),
        );
      }
      _bird(canvas);
      if (landed < 1) canvas.restore();
    }
    if (delivery != null) _sparks(canvas, delivery!.value);
    canvas.restore();
    if (spread > 0) {
      final edge = width / size.width;
      canvas.drawRect(
        bounds,
        Paint()
          ..shader = LinearGradient(
            colors: [
              wall.withValues(alpha: 0),
              wall.withValues(alpha: spread),
            ],
            stops: [edge.clamp(0, 1), (edge + .13).clamp(0, 1)],
          ).createShader(bounds),
      );
      _stardust(canvas, width, tall * .62 + 20 * scale, spread);
    }
  }

  // A line of light curls from the window towards the welcome.
  void _stardust(Canvas canvas, double width, double height, double spread) {
    if (height < 80) return;
    final color = dark ? const Color(0xffffd477) : const Color(0xffaf5336);
    final trail = Path()
      ..moveTo(width * .12, height * .84)
      ..cubicTo(
        width * .22,
        height * .16,
        width * .8,
        height * .26,
        width * .61,
        height * .61,
      )
      ..cubicTo(
        width * .47,
        height * .85,
        width * .37,
        height * .12,
        width * .98,
        height * .33,
      );
    final arc = trail.computeMetrics().first;
    final ink = Paint()..color = color.withValues(alpha: .55 * spread);
    for (double d = 0; d < arc.length * spread; d += 10) {
      canvas.drawCircle(arc.getTangentForOffset(d)!.position, 1.4, ink);
    }
    for (final (i, xy) in const [
      (.08, .38),
      (.24, .65),
      (.35, .21),
      (.44, .79),
      (.62, .13),
      (.78, .63),
      (.9, .18),
      (.99, .56),
    ].indexed) {
      final pulse = 1 + .21 * math.sin(breeze * 4 + i * 2);
      final point = Offset(width * xy.$1, height * xy.$2);
      _star(canvas, point, (i.isEven ? 4 : 9) * pulse * spread, color);
    }
    final head = arc.getTangentForOffset(arc.length * spread)!.position;
    _star(canvas, head, (14 + 2 * math.sin(breeze * 3)) * spread, color);
  }

  void _window(Canvas canvas) {
    const frame = Rect.fromLTRB(22, 26, 112, 150);
    final arch = RRect.fromRectAndCorners(
      frame,
      topLeft: const Radius.circular(45),
      topRight: const Radius.circular(45),
      bottomLeft: const Radius.circular(4),
      bottomRight: const Radius.circular(4),
    );
    canvas.save();
    canvas.clipRRect(arch);
    ObservatoryWindow.paint(canvas, dark, idle);
    canvas.restore();

    final wood = Paint()
      ..color = dark ? _mix(study.sheet, study.ink, .22) : study.sheet
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6;
    canvas.drawRRect(arch, wood);
    wood.strokeWidth = 3.5;
    // The two casements swing in after the bird clears the sill.
    final shut = const Interval(
      .71,
      .95,
      curve: Curves.easeInOutCubic,
    ).transform(arrival);
    final extent = 45 * math.sin(shut * math.pi / 2);
    final depth = 11 * math.sin(shut * math.pi);
    for (final side in [-1, 1]) {
      if (shut == 0) continue;
      final hinge = 67.0 + side * 45;
      final edge = hinge - side * extent;
      final pane = Path()
        ..moveTo(hinge, 71)
        ..cubicTo(
          hinge,
          46 - depth,
          edge + side * extent * .55,
          26 - depth,
          edge,
          26 - depth,
        )
        ..lineTo(edge, 150 + depth)
        ..lineTo(hinge, 150)
        ..close();
      canvas.drawPath(
        pane,
        Paint()..color = study.accent.withValues(alpha: .09 * (1 - shut)),
      );
      canvas.drawLine(Offset(hinge, 92), Offset(edge, 92), wood);
      if (shut < 1) canvas.drawPath(pane, wood);
    }
    if (shut == 1) {
      canvas.drawLine(const Offset(67, 26), const Offset(67, 150), wood);
    }
    canvas.drawRRect(
      RRect.fromLTRBR(13, 149, 121, 158, const Radius.circular(3)),
      Paint()..color = wood.color,
    );
  }

  // The wings hinge at the same crease as the folded bird on the sign-in page.
  void _bird(Canvas canvas) {
    final beat =
        (.46 + .32 * lift) * math.sin(breeze * 15) +
        .24 * math.sin(breeze * 11) +
        .48 * flight * math.sin(mail * math.pi * 6);
    final position = Offset(
      147 + 128 * mail + 4 * lift + 3 * math.sin(breeze * 2),
      50 -
          4 * mail -
          18 * flight -
          (8 * lift + 4.5 * math.sin(breeze * 3)) * (1 - flight) +
          1.4 * beat,
    );
    final pitch =
        -.08 -
        .08 * math.sin(phase) -
        .07 * math.sin(breeze * 3 + .8) -
        .24 * math.sin(mail * math.pi * 2);
    canvas.save();
    canvas.translate(position.dx, position.dy);
    canvas.rotate(pitch);
    void fold(int color, List<Offset> corners) => canvas.drawPath(
      Path()..addPolygon(corners, true),
      Paint()..color = Color(color),
    );
    const joint = Offset(0, 4), back = Offset(7, -3), breast = Offset(9, 11);
    final tip = Offset(-18 - 3 * beat, -19 + 15 * beat);
    fold(0xff168075, [
      back,
      Offset(1, -16 + 12 * beat),
      const Offset(-6, -4),
      joint,
    ]);
    fold(0xfff5803b, [
      const Offset(-27, 6),
      joint,
      breast,
      const Offset(-15, 11),
    ]);
    fold(0xffc44836, [joint, breast, const Offset(-19, 20)]);
    fold(0xffffb331, [tip, back, breast, joint]);
    fold(0xffffdc6a, [tip, back, joint]);
    fold(0xfff68230, [
      back,
      const Offset(16, -15),
      const Offset(24, -9),
      breast,
    ]);
    fold(0xffffcb45, [const Offset(16, -15), const Offset(24, -9), back]);
    fold(0xffd54a31, [
      const Offset(24, -9),
      const Offset(30, -3),
      const Offset(21, -5),
    ]);
    canvas.drawCircle(
      const Offset(17, -9),
      1.4,
      Paint()..color = const Color(0xff35213b),
    );
    canvas.restore();
    if (mail > 0 || delivery != null) {
      final beak =
          position +
          Offset.fromDirection(pitch, 27) +
          Offset.fromDirection(pitch - math.pi / 2, 4);
      _letter(
        canvas,
        beak,
        pitch + .4 + .13 * math.sin(breeze * 4) + flight * .55,
      );
    }
  }

  void _letter(Canvas canvas, Offset beak, double angle) {
    // Let go above the book. The envelope swings past the spine, then
    // settles flat as the shade comes to rest.
    final time = delivery?.value ?? 0;
    final drop = const Interval(.36, .76).transform(time);
    final sway = math.sin(drop * math.pi);
    final settle = const Interval(.76, .9).transform(time);
    final scale = delivery == null ? Curves.easeOut.transform(mail) : 1.0;
    final corner =
        Offset.lerp(beak, const Offset(119, 151), drop)! +
        Offset(-21 * sway, -12 * sway - 3 * math.sin(settle * math.pi));
    canvas.save();
    canvas.translate(corner.dx, corner.dy);
    canvas.rotate(lerpDouble(angle, .13, drop)! - .7 * sway);
    canvas.scale(scale);
    final envelope = RRect.fromLTRBR(-1, 0, 26, 18, const Radius.circular(2));
    canvas.drawRRect(
      envelope.shift(const Offset(0, 1.5)),
      Paint()..color = Colors.black.withValues(alpha: .18 * drop),
    );
    canvas.drawRRect(envelope, Paint()..color = const Color(0xffffd699));
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(12.5, 12)
        ..lineTo(25, 0)
        ..close(),
      Paint()..color = const Color(0xfffff7e3),
    );
    canvas.drawCircle(const Offset(12.5, 11), 2.6, Paint()..color = _coral);
    canvas.restore();
  }

  void _sparks(Canvas canvas, double time) {
    if (time <= .74 || time >= 1) return;
    for (final (x, y, delay) in const [
      (112.0, 134.0, .0),
      (143.0, 111.0, .025),
      (171.0, 130.0, .06),
    ]) {
      final progress = Interval(.74 + delay, 1).transform(time);
      if (progress == 0) continue;
      final radius = 5 * math.sin(progress * math.pi);
      final point = Offset.lerp(
        const Offset(132, 154),
        Offset(x, y),
        Curves.easeOut.transform(progress),
      )!;
      _star(
        canvas,
        point,
        radius,
        dark ? const Color(0xffffe490) : study.accent,
      );
    }
  }

  void _star(Canvas canvas, Offset point, double radius, Color color) {
    canvas.save();
    canvas.translate(point.dx, point.dy);
    canvas.scale(radius);
    canvas.drawPath(
      Path()
        ..moveTo(0, -1.4)
        ..quadraticBezierTo(.1, -.1, 1, 0)
        ..quadraticBezierTo(.1, .1, 0, 1.4)
        ..quadraticBezierTo(-.1, .1, -1, 0)
        ..quadraticBezierTo(-.1, -.1, 0, -1.4),
      Paint()..color = color,
    );
    canvas.restore();
  }

  void _socket(Canvas canvas) {
    final plate = RRect.fromLTRBR(296, 104, 328, 138, const Radius.circular(8));
    canvas.drawRRect(
      plate,
      Paint()..color = dark ? _mix(study.sheet, study.ink, .22) : study.sheet,
    );
    final hole = Paint()..color = _mix(study.paper, study.ink, dark ? .02 : .8);
    canvas.drawCircle(const Offset(307, 121), 2.4, hole);
    canvas.drawCircle(const Offset(317, 121), 2.4, hole);
  }

  void _beam(Canvas canvas, double light, double tilt) {
    // Project the beam from both edges of the moving lampshade.
    final bulb =
        const Offset(212, 72) + Offset.fromDirection(tilt + math.pi / 2, 28);
    final edge = Offset.fromDirection(tilt, 29);
    final left = bulb - edge, right = bulb + edge;
    final aim = (math.tan(.38) - math.tan(tilt)) * 100;
    final halo = Rect.fromCircle(center: bulb, radius: 78);
    canvas.drawOval(
      halo,
      Paint()
        ..shader = RadialGradient(
          colors: [
            study.gold.withValues(alpha: .4 * light),
            study.gold.withValues(alpha: 0),
          ],
        ).createShader(halo),
    );
    final beam = Path()
      ..moveTo(left.dx, left.dy)
      ..lineTo(right.dx, right.dy)
      ..lineTo(218 + aim, _deskLine)
      ..lineTo(94 + aim, _deskLine)
      ..close();
    canvas.drawPath(
      beam,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [
            study.gold.withValues(alpha: (dark ? .5 : .75) * light),
            study.gold.withValues(alpha: (dark ? .12 : .3) * light),
          ],
        ).createShader(beam.getBounds()),
    );
    canvas.drawOval(
      const Rect.fromLTRB(90, 183, 222, 199).shift(Offset(aim, 0)),
      Paint()..color = study.gold.withValues(alpha: (dark ? .4 : .7) * light),
    );
  }

  void _book(Canvas canvas, double light) {
    canvas.save();
    canvas.translate(156, 0);
    final cover = Paint()..color = _coral;
    final page = Paint()
      ..color = _mix(
        dark ? _mix(study.sheet, study.ink, .62) : study.sheet,
        dark ? const Color(0xFFFFF3DC) : study.sheet,
        light,
      );
    final text = Paint()
      ..color = _mix(page.color, dark ? study.paper : study.ink, .45)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (final flip in const [-1.0, 1.0]) {
      canvas.save();
      canvas.scale(flip, 1);
      canvas.drawPath(
        Path()
          ..moveTo(0, 193)
          ..lineTo(50, 187)
          ..lineTo(47, 145)
          ..lineTo(0, 152)
          ..close(),
        cover,
      );
      canvas.drawPath(
        Path()
          ..moveTo(0, 189)
          ..quadraticBezierTo(20, 178, 45, 183)
          ..lineTo(42, 141)
          ..quadraticBezierTo(18, 137, 0, 148)
          ..close(),
        page,
      );
      for (var line = 0; line < 4; line++) {
        final y = 151.0 + line * 7.5;
        canvas.drawLine(
          Offset(8, y + 2.5),
          Offset(line == 3 ? 24 : 36, y - (line == 3 ? .5 : 1)),
          text,
        );
      }
      canvas.restore();
    }
    canvas.restore();
  }

  void _cord(Canvas canvas, double plug) {
    Offset along(Offset from, Offset to) => Offset.lerp(from, to, plug)!;
    // It lifts off the desk in an arc rather than cutting straight across.
    final arc = math.sin(plug * math.pi);
    final at =
        along(const Offset(300, 180), const Offset(312, 121)) -
        Offset(15 * arc, 7 * arc);
    final turn = lerpDouble(-1.25, 0, plug)! + .34 * arc;
    final recoil = const Interval(.53, .84).transform(t);
    final wave = 15 * math.sin(recoil * 2 * math.pi) * (1 - recoil);
    final tail = at + Offset(-math.sin(turn), math.cos(turn)) * 11;
    canvas.drawPath(
      Path()
        ..moveTo(252, 186)
        ..cubicTo(
          along(const Offset(262, 208), const Offset(276, 212)).dx,
          along(const Offset(262, 208), const Offset(276, 212)).dy,
          along(const Offset(270, 172), const Offset(312, 206)).dx + wave,
          along(const Offset(270, 172), const Offset(312, 206)).dy,
          tail.dx,
          tail.dy,
        ),
      Paint()
        ..color = _coral
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.4
        ..strokeCap = StrokeCap.round,
    );
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(turn);
    final out = 9 * (1 - Curves.easeIn.transform(plug));
    if (out > .2) {
      final prong = Paint()
        ..color = dark ? study.ink : _mix(study.paper, study.ink, .45)
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(const Offset(-4, -7), Offset(-4, -7 - out), prong);
      canvas.drawLine(const Offset(4, -7), Offset(4, -7 - out), prong);
    }
    canvas.drawRRect(
      RRect.fromLTRBR(-10, -8, 10, 9, const Radius.circular(6)),
      Paint()..color = _coral,
    );
    canvas.restore();
  }

  void _lamp(Canvas canvas, double light, double tilt) {
    final body = Paint()..color = study.accent;
    final arm = Paint()
      ..color = study.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(236, 182), const Offset(258, 116), arm);
    canvas.drawLine(const Offset(258, 116), const Offset(212, 72), arm);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        const Rect.fromLTRB(208, 180, 264, 191),
        topLeft: const Radius.circular(11),
        topRight: const Radius.circular(11),
      ),
      body,
    );
    canvas.drawCircle(const Offset(258, 116), 6, Paint()..color = study.gold);

    canvas.save();
    canvas.translate(212, 72);
    canvas.rotate(tilt);
    canvas.drawCircle(
      const Offset(0, 28),
      10,
      Paint()
        ..color = _mix(_mix(study.sheet, study.ink, .2), study.gold, light),
    );
    canvas.drawPath(
      Path()
        ..moveTo(-9, -14)
        ..quadraticBezierTo(0, -22, 9, -14)
        ..quadraticBezierTo(14, 6, 30, 28)
        ..lineTo(-30, 28)
        ..quadraticBezierTo(-14, 6, -9, -14)
        ..close(),
      body,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DeskPainter old) =>
      old.arrival != arrival ||
      old.frameWidth != frameWidth ||
      old.delivery != delivery ||
      old.t != t ||
      old.mail != mail ||
      old.dark != dark ||
      old.paper != paper ||
      old.accent != accent;
}
