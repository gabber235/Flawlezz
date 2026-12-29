import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../engine.dart';
import 'circuit.dart';
import 'craft.dart';

/// Where things lie on the mat, in its own units. The same circuit is packed
/// closer together on a phone so its parts stay large enough to touch.
@immutable
class BenchPlan {
  const BenchPlan._(this.size, this.craft, this.reach, this._centers);

  final Size size;

  /// Scale of the devices themselves.
  final double craft;

  /// Distance from a device to its terminals.
  final double reach;
  final Map<String, Offset> _centers;

  static const wide = BenchPlan._(Size(640, 480), 1, 100, {
    'battery': Offset(162, 122),
    'dial': Offset(478, 122),
    'meter': Offset(162, 362),
    'lamp': Offset(478, 358),
  });
  static const slim = BenchPlan._(Size(400, 440), .7, 68, {
    'battery': Offset(101, 100),
    'dial': Offset(299, 100),
    'meter': Offset(101, 334),
    'lamp': Offset(299, 330),
  });

  Offset center(String device) => _centers[device]!;
  Offset get horn => Offset(center('meter').dx, size.height * .505);

  Offset terminal(Ref terminal) =>
      center(terminal.part) +
      Offset(terminal.name == 'left' ? -reach : reach, 0);

  /// The free terminal nearest to [at], if a plug let go there would reach it.
  Ref? near(Offset at, {Object? except}) {
    Ref? found;
    var best = 36.0;
    for (final candidate in terminals) {
      final distance = (terminal(candidate) - at).distance;
      if (candidate != except && distance < best) {
        best = distance;
        found = candidate;
      }
    }
    return found;
  }

  Map<String, Object?> loose(Offset at) => {
    'x': (at.dx / size.width).clamp(.04, .96),
    'y': (at.dy / size.height).clamp(.05, .95),
  };

  /// The position of every plug. Plugs that share a terminal fan out, so each
  /// one can still be picked up.
  Map<Plug, Offset> plugs(SceneSession session) {
    final crowd = <Ref, int>{};
    return {
      for (final wire in session.wires)
        for (final side in const ['from', 'to'])
          (wire: wire, side: side): switch (session.end(wire, side)) {
            final Ref at =>
              terminal(at) +
                  _fan(crowd.update(at, (n) => n + 1, ifAbsent: () => 0)),
            {'x': final num x, 'y': final num y} => Offset(
              x * size.width,
              y * size.height,
            ),
            _ => size.center(Offset.zero),
          },
    };
  }

  static Offset _fan(int place) =>
      Offset(0, (place.isOdd ? 27.0 : -27.0) * ((place + 1) ~/ 2));
}

/// One end of a wire.
typedef Plug = ({String wire, String side});

double turnOf(double ohms) =>
    math.pi * (.75 + 1.5 * (ohms - minOhms) / (maxOhms - minOhms));

class MatPainter extends CustomPainter {
  MatPainter({
    required this.plan,
    required this.craft,
    required this.session,
    required this.revision,
    required this.held,
    required this.focused,
    required this.scaler,
    this.onPainted,
  });
  final VoidCallback? onPainted;
  final BenchPlan plan;
  final Craft craft;
  final SceneSession session;

  /// Changes whenever anything on the mat may look different.
  final int revision;
  final Plug? held;

  /// The device or plug with keyboard focus.
  final Object? focused;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / plan.size.width);
    _mat(canvas);
    final amps = session.amps;
    for (final device in devices) {
      canvas.save();
      final center = plan.center(device);
      canvas.translate(center.dx, center.dy);
      _straps(canvas, signed: device == 'battery' || device == 'meter');
      canvas.scale(plan.craft);
      switch (device) {
        case 'battery':
          _battery(canvas);
        case 'dial':
          _dial(canvas, session.ohms);
        case 'lamp':
          _lantern(canvas, session.read('lamp', 'power'));
        case 'meter':
          _meter(canvas, amps);
      }
      canvas.restore();
    }
    _wires(canvas);
    onPainted?.call();
  }

  void _letter(
    Canvas canvas,
    String text,
    Offset at, {
    required double size,
    required Color color,
    FontWeight weight = FontWeight.w700,
  }) => letter(
    canvas,
    text,
    at,
    size: size,
    color: color,
    weight: weight,
    scaler: scaler,
  );

  void _mat(Canvas canvas) {
    final area = Offset.zero & plan.size;
    final shape = RRect.fromRectAndRadius(
      area.deflate(3),
      const Radius.circular(20),
    );
    canvas.drawRRect(
      shape.shift(const Offset(0, 7)),
      Paint()
        ..color = craft.shadow
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
    );
    canvas.drawRRect(
      shape.shift(const Offset(0, 3)),
      Paint()..color = craft.matEdge,
    );
    canvas.drawRRect(shape, Paint()..color = craft.mat);
    canvas.save();
    canvas.clipRRect(shape);
    // A sheen across one corner, cut rather than blended, like the bird.
    fold(canvas, Colors.white.withValues(alpha: .035), [
      Offset.zero,
      Offset(area.width * .72, 0),
      Offset(area.width * .2, area.height),
      Offset(0, area.height),
    ]);
    const margin = 20.0;
    final grid = area.deflate(margin);
    final fine = Paint()..color = craft.matLine.withValues(alpha: .09);
    final strong = Paint()
      ..color = craft.matLine.withValues(alpha: .22)
      ..strokeWidth = 1.2;
    for (var x = grid.left, i = 0; x <= grid.right + .1; x += 20, i++) {
      canvas.drawLine(
        Offset(x, grid.top),
        Offset(x, grid.bottom),
        i % 5 == 0 ? strong : fine,
      );
      canvas.drawLine(
        Offset(x, grid.bottom),
        Offset(x, grid.bottom + (i % 5 == 0 ? 9 : 5)),
        strong,
      );
    }
    for (var y = grid.bottom, i = 0; y >= grid.top - .1; y -= 20, i++) {
      canvas.drawLine(
        Offset(grid.left, y),
        Offset(grid.right, y),
        i % 5 == 0 ? strong : fine,
      );
      canvas.drawLine(
        Offset(grid.left - (i % 5 == 0 ? 9 : 5), y),
        Offset(grid.left, y),
        strong,
      );
    }
    canvas.restore();
  }

  void _straps(Canvas canvas, {required bool signed}) {
    canvas.drawLine(
      Offset(-plan.reach, 3),
      Offset(plan.reach, 3),
      Paint()
        ..color = craft.shadow
        ..strokeWidth = 9,
    );
    canvas.drawLine(
      Offset(-plan.reach, 0),
      Offset(plan.reach, 0),
      Paint()
        ..color = const Color(0xffe7bf72)
        ..strokeWidth = 7,
    );
    for (final x in [-plan.reach, plan.reach]) {
      canvas.drawCircle(Offset(x, 2), 13, Paint()..color = craft.shadow);
      canvas.drawCircle(Offset(x, 0), 12.5, Paint()..color = Craft.goldLight);
      canvas.drawCircle(Offset(x, 0), 9, Paint()..color = Craft.goldDeep);
      canvas.drawCircle(Offset(x, 0), 5.5, Paint()..color = craft.matEdge);
      if (signed) {
        _letter(
          canvas,
          x < 0 ? '−' : '+',
          Offset(x, -25),
          size: 23,
          color: Craft.cream,
        );
      }
    }
  }

  void _shade(Canvas canvas, List<Offset> outline) => canvas.drawPath(
    Path()..addPolygon([
      for (final point in outline) point + const Offset(5, 8),
    ], true),
    Paint()
      ..color = craft.shadow
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
  );

  void _battery(Canvas canvas) {
    _shade(canvas, const [
      Offset(-64, -28),
      Offset(-52, -42),
      Offset(68, -42),
      Offset(68, 24),
      Offset(56, 38),
      Offset(-64, 38),
    ]);
    fold(canvas, Craft.goldDeep, const [
      Offset(60, -20),
      Offset(72, -22),
      Offset(72, 12),
      Offset(60, 14),
    ]);
    fold(canvas, Craft.plumLight, const [
      Offset(-64, -26),
      Offset(-52, -42),
      Offset(26, -42),
      Offset(16, -26),
    ]);
    fold(canvas, Craft.goldLight, const [
      Offset(16, -26),
      Offset(26, -42),
      Offset(66, -42),
      Offset(54, -26),
    ]);
    fold(canvas, Craft.plum, const [
      Offset(-64, -26),
      Offset(16, -26),
      Offset(16, 38),
      Offset(-64, 38),
    ]);
    fold(canvas, Craft.plumDeep, const [
      Offset(-64, 38),
      Offset(16, -26),
      Offset(16, 38),
    ]);
    fold(canvas, Craft.gold, const [
      Offset(16, -26),
      Offset(54, -26),
      Offset(54, 38),
      Offset(16, 38),
    ]);
    fold(canvas, Craft.goldDeep, const [
      Offset(54, -26),
      Offset(66, -42),
      Offset(66, 24),
      Offset(54, 38),
    ]);
    _letter(canvas, '6 V', const Offset(-24, 6), size: 25, color: Craft.cream);
    _letter(canvas, '+', const Offset(35, 5), size: 30, color: Craft.ink);
  }

  void _dial(Canvas canvas, double ohms) {
    final tick = Paint()
      ..color = Craft.cream
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    for (var mark = 1; mark <= 10; mark++) {
      final way = Offset.fromDirection(turnOf(mark.toDouble()));
      canvas.drawLine(way * 57, way * (mark % 3 == 1 ? 65 : 61), tick);
      if (mark % 3 == 1) {
        _letter(
          canvas,
          '$mark',
          way * 77,
          size: 17,
          color: Craft.cream,
          weight: FontWeight.w600,
        );
      }
    }
    if (focused == 'dial') _ring(canvas, Offset.zero, 53);
    final turn = turnOf(ohms);
    const sides = 12;
    Offset corner(int i, double radius) =>
        Offset.fromDirection(turn + (i + .5) * 2 * math.pi / sides, radius);
    _shade(canvas, [for (var i = 0; i < sides; i++) corner(i, 48)]);
    // The light stays above the bench while the knob turns beneath it.
    double light(int i, double from) =>
        (math.cos(turn + i * 2 * math.pi / sides - from) + 1) / 2;
    for (var i = 0; i < sides; i++) {
      fold(
        canvas,
        Color.lerp(Craft.goldDeep, Craft.goldLight, light(i, -2.2))!,
        [corner(i - 1, 48), corner(i, 48), corner(i, 34), corner(i - 1, 34)],
      );
    }
    for (var i = 0; i < sides; i++) {
      fold(
        canvas,
        Color.lerp(const Color(0xfffff0c4), Craft.cream, light(i, 1))!,
        [Offset.zero, corner(i - 1, 34.4), corner(i, 34.4)],
      );
    }
    final point = Offset.fromDirection(turn);
    final side = Offset(-point.dy, point.dx);
    fold(canvas, Craft.coralDeep, [
      point * 52,
      point * 33 + side * 8,
      point * 37,
      point * 33 - side * 8,
    ]);
    _letter(
      canvas,
      ohms.toStringAsFixed(1),
      const Offset(0, -5),
      size: 25,
      color: Craft.ink,
    );
    _letter(canvas, 'Ω', const Offset(0, 16), size: 17, color: Craft.inkSoft);
  }

  void _lantern(Canvas canvas, Object power) {
    final glow = switch (power) {
      Quantity(:final value) => math.sqrt(value / 9).clamp(0.0, 1.0),
      _ => 0.0,
    };
    if (glow > 0) {
      final halo = Rect.fromCircle(center: Offset.zero, radius: 105);
      canvas.drawOval(
        halo,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xffffdf8a).withValues(alpha: .62 * glow),
              const Color(0xffffc65c).withValues(alpha: 0),
            ],
          ).createShader(halo),
      );
    }
    const across = [-1.0, -.62, -.2, .22, .64, 1.0];
    const top = -42.0, waist = 0.0, bottom = 40.0;
    _shade(canvas, const [
      Offset(-26, top),
      Offset(26, top),
      Offset(46, waist),
      Offset(26, bottom),
      Offset(-26, bottom),
      Offset(-46, waist),
    ]);
    for (var i = 0; i < 5; i++) {
      final middle = 1 - (across[i] + across[i + 1]).abs() / 2;
      // Lit paper runs from deep amber to nearly white, never through grey.
      Color paper(double lift) => glow == 0
          ? Color.lerp(
              const Color(0xff6d5c9c),
              const Color(0xffb8a6e2),
              middle * .7 + lift,
            )!
          : Color.lerp(
              const Color(0xffbb6b2c),
              const Color(0xfffff3c4),
              (.75 * glow + .35 * middle + lift).clamp(0, 1),
            )!;
      fold(canvas, paper(.2), [
        Offset(across[i] * 26, top),
        Offset(across[i + 1] * 26, top),
        Offset(across[i + 1] * 46, waist),
        Offset(across[i] * 46, waist),
      ]);
      fold(canvas, paper(0), [
        Offset(across[i] * 46, waist),
        Offset(across[i + 1] * 46, waist),
        Offset(across[i + 1] * 26, bottom),
        Offset(across[i] * 26, bottom),
      ]);
    }
    fold(canvas, Craft.plumDeep, const [
      Offset(-28, -40),
      Offset(-21, -51),
      Offset(21, -51),
      Offset(28, -40),
    ]);
    fold(canvas, Craft.plumDeep, const [
      Offset(-28, 39),
      Offset(28, 39),
      Offset(20, 48),
      Offset(-20, 48),
    ]);
    _letter(canvas, '1 Ω', const Offset(0, 66), size: 20, color: Craft.cream);
  }

  void _meter(Canvas canvas, Object amps) {
    const outline = [
      Offset(-66, -44),
      Offset(-56, -56),
      Offset(56, -56),
      Offset(66, -44),
      Offset(66, 46),
      Offset(56, 56),
      Offset(-56, 56),
      Offset(-66, 46),
    ];
    _shade(canvas, outline);
    fold(canvas, Craft.plum, outline);
    fold(canvas, Craft.plumLight, const [
      Offset(-66, -44),
      Offset(-56, -56),
      Offset(56, -56),
      Offset(66, -44),
    ]);
    fold(canvas, Craft.plumDeep, const [
      Offset(66, -44),
      Offset(66, 46),
      Offset(56, 56),
      Offset(-56, 56),
    ]);
    fold(canvas, Craft.cream, const [
      Offset(-57, -44),
      Offset(57, -44),
      Offset(57, 19),
      Offset(-57, 19),
    ]);
    const pivot = Offset(0, 15);
    // The scale ends at 4 A, like the sound that can follow it.
    double angle(num value) => math.pi * (-.84 + .68 * value / 4);
    final tick = Paint()
      ..color = Craft.ink
      ..strokeWidth = 1.8;
    for (var i = 0; i <= 8; i++) {
      final way = Offset.fromDirection(angle(i / 2));
      canvas.drawLine(
        pivot + way * (i.isEven ? 41 : 45),
        pivot + way * 50,
        tick,
      );
      if (i % 4 == 0) {
        _letter(
          canvas,
          '${i ~/ 2}',
          pivot + way * 31,
          size: 15,
          color: Craft.ink,
        );
      }
    }
    if (amps case Quantity(:final value)) {
      canvas.drawLine(
        pivot,
        pivot + Offset.fromDirection(angle(value.clamp(-.35, 4.35)), 46),
        Paint()
          ..color = Craft.coralDeep
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.drawCircle(pivot, 6, Paint()..color = Craft.plumDeep);
    _letter(
      canvas,
      switch (amps) {
        Quantity(:final value) => '${ampsText(value)} A',
        _ => 'no reading',
      },
      const Offset(0, 37),
      size: amps is Quantity ? 23 : 18,
      color: Craft.cream,
    );
  }

  void _wires(Canvas canvas) {
    final plugs = plan.plugs(session);
    for (final wire in session.wires) {
      final from = plugs[(wire: wire, side: 'from')]!;
      final to = plugs[(wire: wire, side: 'to')]!;
      final color =
          Craft.wires[session.parts[wire]!.inputs['hue']! as int].color;
      final lift = held?.wire == wire ? 1.0 : 0.0;
      final path = _run(
        from,
        _lead(session.end(wire, 'from')),
        to,
        _lead(session.end(wire, 'to')),
      );
      Paint pen(Color color, double width) => Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(
        path.shift(Offset(3 + 3 * lift, 5 + 6 * lift)),
        pen(craft.shadow, 7),
      );
      canvas.drawPath(path, pen(Color.lerp(color, Craft.ink, .35)!, 8));
      canvas.drawPath(path.shift(const Offset(-.6, -1)), pen(color, 5));
    }
    if (held case final held?) {
      final other = session.end(held.wire, held.side == 'from' ? 'to' : 'from');
      for (final terminal in terminals) {
        if (terminal == other) continue;
        final chosen = session.end(held.wire, held.side) == terminal;
        canvas.drawCircle(
          plan.terminal(terminal),
          chosen ? 23 : 18,
          Paint()
            ..color = chosen ? Craft.goldLight : Craft.cream
            ..style = PaintingStyle.stroke
            ..strokeWidth = chosen ? 4 : 2,
        );
      }
    }
    for (final MapEntry(key: plug, value: at) in plugs.entries) {
      final color =
          Craft.wires[session.parts[plug.wire]!.inputs['hue']! as int].color;
      final lifted = plug == held;
      final radius = lifted ? 14.0 : 11.0;
      canvas.drawCircle(
        at + Offset(2, lifted ? 8 : 3),
        radius,
        Paint()..color = craft.shadow,
      );
      if (plug == focused) _ring(canvas, at, radius + 5);
      Offset corner(int i, double r) =>
          at + Offset.fromDirection((i + .5) * math.pi / 3, r);
      fold(canvas, Color.lerp(color, Craft.ink, .42)!, [
        for (var i = 0; i < 6; i++) corner(i, radius + 1),
      ]);
      fold(canvas, color, [
        for (var i = 0; i < 6; i++)
          corner(i, radius - 1.5) - const Offset(0, 1),
      ]);
      fold(canvas, Colors.white.withValues(alpha: .45), [
        at,
        corner(3, radius - 2),
        corner(4, radius - 2),
      ]);
    }
  }

  void _ring(Canvas canvas, Offset at, double radius) => canvas.drawCircle(
    at,
    radius,
    Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5,
  );

  /// The way a wire leaves a terminal, so it never crosses its own device.
  static Offset _lead(Object end) => switch (end) {
    Ref(name: 'left') => const Offset(-1, 0),
    Ref() => const Offset(1, 0),
    _ => Offset.zero,
  };

  Path _run(Offset from, Offset out, Offset to, Offset into) {
    final span = (to - from).distance;
    final pull = math.min(span * .45, 50 * plan.craft);
    final sag = Offset(0, math.min(26, span * .13));
    final first = from + out * pull + sag, last = to + into * pull + sag;
    return Path()
      ..moveTo(from.dx, from.dy)
      ..cubicTo(first.dx, first.dy, last.dx, last.dy, to.dx, to.dy);
  }

  @override
  bool shouldRepaint(MatPainter old) =>
      old.revision != revision ||
      old.plan != plan ||
      old.craft.dark != craft.dark ||
      old.held != held ||
      old.focused != focused ||
      old.scaler != scaler ||
      old.session != session;
}

/// Two decimals, without a negative zero.
String ampsText(num amps) {
  final text = amps.toStringAsFixed(2);
  return (text == '-0.00' ? '0.00' : text).replaceFirst('-', '−');
}

/// The paper horn that turns a reading into a pitch. It unfolds with [open].
class HornPainter extends CustomPainter {
  const HornPainter({
    required this.craft,
    required this.open,
    required this.pitch,
    required this.sounding,
  });
  final Craft craft;
  final double open;

  /// Position in the pitch range from 0 to 1, or null without a reading.
  final double? pitch;
  final bool sounding;

  static const size = Size(150, 100);

  @override
  void paint(Canvas canvas, Size area) {
    canvas.scale(area.width / size.width);
    // A thread to the meter shows what the sound listens to.
    final thread = Paint()
      ..color = Craft.wires[2].color
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    for (var y = 72.0; y < 72 + 52 * open; y += 7) {
      canvas.drawLine(Offset(55, y), Offset(55, y + 3), thread);
    }
    canvas.translate(55, 74);
    canvas.scale(open);
    canvas.translate(-55, -74);
    fold(canvas, craft.shadow, const [
      Offset(28, 78),
      Offset(88, 78),
      Offset(80, 86),
      Offset(36, 86),
    ]);
    fold(canvas, Craft.plumDeep, const [
      Offset(48, 52),
      Offset(62, 52),
      Offset(78, 78),
      Offset(30, 78),
    ]);
    fold(canvas, Craft.plumLight, const [
      Offset(48, 52),
      Offset(55, 52),
      Offset(52, 78),
      Offset(30, 78),
    ]);
    const throat = Offset(28, 56);
    const bell = [
      Offset(82, 8),
      Offset(100, 16),
      Offset(107, 37),
      Offset(100, 58),
      Offset(82, 66),
      Offset(73, 37),
    ];
    fold(canvas, Craft.teal, [throat, bell[0], bell[5]]);
    fold(canvas, Craft.gold, [throat, bell[5], bell[4]]);
    fold(canvas, Craft.goldDeep, [throat, bell[4], const Offset(40, 63)]);
    fold(canvas, Craft.coralDeep, bell);
    fold(canvas, Craft.coral, [bell[0], bell[1], bell[2], bell[5]]);
    fold(canvas, Craft.plumDeep, const [
      Offset(84, 22),
      Offset(94, 27),
      Offset(98, 38),
      Offset(94, 48),
      Offset(84, 53),
      Offset(80, 38),
    ]);
    if (sounding) {
      final pitch = this.pitch;
      if (pitch == null) return;
      // Higher sounds are drawn as waves that lie closer together.
      final gap = 13 - 7 * pitch;
      for (var i = 0; i < 3 + (3 * pitch).round(); i++) {
        final radius = 14 + gap * i;
        canvas.drawArc(
          Rect.fromCircle(center: const Offset(100, 37), radius: radius),
          -.62,
          1.24,
          false,
          Paint()
            ..color = Craft.goldLight.withValues(alpha: 1 - i * .13)
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = 3,
        );
      }
    } else {
      final slash = Paint()
        ..color = Craft.cream
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      canvas
        ..drawLine(const Offset(118, 31), const Offset(130, 43), slash)
        ..drawLine(const Offset(130, 31), const Offset(118, 43), slash);
    }
  }

  @override
  bool shouldRepaint(HornPainter old) =>
      old.open != open ||
      old.pitch != pitch ||
      old.sounding != sounding ||
      old.craft.dark != craft.dark;
}
