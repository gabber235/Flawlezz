import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../study.dart';
import '../transfer/strokes.dart';
import 'take.dart';

const mat = Color(0xff19494e),
    rim = Color(0xff163f44),
    cream = Color(0xfffff1d8),
    mint = Color(0xff9aeacb),
    gold = Color(0xffffce77),
    plum = Color(0xff2e2947),
    lilac = Color(0xffdecfff);

Paint _fill(Color color) => Paint()..color = color;
Paint _line(Color color, double width) => _fill(color)
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

/// The illustrations use the same local coordinates on the shelf and the mat.
class PieceArt extends CustomPainter {
  const PieceArt(this.kind);
  final Piece kind;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(math.min(size.width / 130, size.height / 80));
    draw(canvas, kind);
    canvas.restore();
  }

  /// Without [on], screens and status lights are dark.
  static void draw(Canvas c, Piece kind, {bool on = true}) {
    void box(double x, double y, double w, double h, double r, int color) =>
        c.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, w, h),
            Radius.circular(r),
          ),
          _fill(Color(color)),
        );
    void shape(List<Offset> points, int color) =>
        c.drawPath(Path()..addPolygon(points, true), _fill(Color(color)));
    switch (kind) {
      case Piece.laptop:
        box(-51, -38, 102, 70, 9, 0xff96dbc8);
        box(-43, -30, 86, 54, 4, 0xff20334a);
        shape(const [
          Offset(-65, 30),
          Offset(65, 30),
          Offset(59, 40),
          Offset(-59, 40),
        ], 0xff58afaa);
        shape(const [
          Offset(-65, 30),
          Offset(-55, 24),
          Offset(55, 24),
          Offset(65, 30),
        ], 0xffc6f4d8);
        if (on) {
          c.drawPath(
            Path()
              ..moveTo(-17, -13)
              ..lineTo(-7, -3)
              ..lineTo(-17, 7)
              ..moveTo(0, 7)
              ..lineTo(15, 7),
            _line(mint, 4),
          );
        }
      case Piece.server:
        shape(const [
          Offset(-55, -29),
          Offset(-44, -39),
          Offset(44, -39),
          Offset(55, -29),
          Offset(55, 27),
          Offset(48, 34),
          Offset(-48, 34),
          Offset(-55, 27),
        ], 0xffe58d47);
        box(-55, -30, 110, 56, 8, 0xffffce77);
        for (final y in [-12.0, 12.0]) {
          box(-44, y - 9, 88, 17, 4, 0xff463350);
          c.drawLine(
            Offset(-33, y),
            Offset(-2, y),
            _line(const Color(0xff9683ab), 4),
          );
          c.drawCircle(
            Offset(33, y),
            3.5,
            _fill(on ? mint : const Color(0xff6b5a78)),
          );
        }
      case Piece.database:
        c.drawPath(
          Path()
            ..moveTo(-44, -26)
            ..lineTo(44, -26)
            ..lineTo(44, 26)
            ..arcTo(const Rect.fromLTWH(-44, 12, 88, 28), 0, math.pi, false)
            ..close(),
          _fill(const Color(0xffab82dc)),
        );
        for (final y in [-10.0, 9.0]) {
          c.drawArc(
            Rect.fromLTWH(-44, y - 14, 88, 28),
            0,
            math.pi,
            false,
            _line(const Color(0xff664685), 4),
          );
        }
        c.drawOval(
          const Rect.fromLTWH(-44, -41, 88, 30),
          _fill(const Color(0xffe4caff)),
        );
        for (final y in [-10.0, 8.0, 25.0]) {
          c.drawLine(
            Offset(-33, y),
            Offset(-33, y + 5),
            _line(const Color(0xffeddbff), 4),
          );
        }
      case Piece.note:
        c.save();
        c.rotate(-.1);
        box(-37, -34, 74, 68, 6, 0xffffdf93);
        for (final y in [-13.0, 0.0, 13.0]) {
          c.drawLine(
            Offset(-22, y),
            Offset(y == 13 ? 6 : 22, y),
            _line(const Color(0xffb17946), 4),
          );
        }
        c.restore();
    }
  }

  @override
  bool shouldRepaint(PieceArt oldDelegate) => oldDelegate.kind != kind;
}

Offset socket(Device d, int side) => d.at + Offset(d.kind.socket * side, 0);

/// Drawing, hit testing and packet travel share this curve, including when
/// the machines trade places or the packet goes against the cable direction.
List<Offset> cord(Offset a, Offset b, int side) {
  final reach = math.max(38.0, (b.dx - a.dx).abs() * .38);
  final bend = Offset(side * reach, 0);
  final sag = Offset(0, math.min(48, (b - a).distance * .14));
  return [
    for (var i = 0; i <= 36; i++)
      _cubic(a, a + bend + sag, b - bend + sag, b, i / 36),
  ];
}

Offset _cubic(Offset a, Offset b, Offset c, Offset d, double t) {
  final s = 1 - t;
  return a * (s * s * s) +
      b * (3 * s * s * t) +
      c * (3 * s * t * t) +
      d * (t * t * t);
}

List<Offset> between(Device a, Device b) {
  final side = a.at.dx <= b.at.dx ? 1 : -1;
  return cord(socket(a, side), socket(b, -side), side);
}

/// Count crossings, not nearby samples. A single pass along a cable should
/// never erase it, even with a very high pointer sampling rate.
bool scratched(List<Offset> marks, List<Offset> target) {
  if (marks.length < 5) return false;
  double cross(Offset a, Offset b) => a.dx * b.dy - a.dy * b.dx;
  var count = 0;
  var sinceCrossing = double.infinity;
  for (var i = 1; i < marks.length; i++) {
    final p = marks[i - 1], v = marks[i] - p;
    sinceCrossing += v.distance;
    for (var j = 1; j < target.length; j++) {
      final q = target[j - 1], u = target[j] - q;
      final det = cross(v, u);
      if (det.abs() < .001) continue;
      final t = cross(q - p, u) / det, r = cross(q - p, v) / det;
      if (t > 0 && t <= 1 && r >= 0 && r <= 1) {
        if (sinceCrossing - v.distance * (1 - t) > 8) {
          if (++count >= 4) return true;
          sinceCrossing = v.distance * (1 - t);
        }
        break;
      }
    }
  }
  return false;
}

class DeskGrid extends CustomPainter {
  const DeskGrid(this.origin, this.scale);
  final Offset origin;
  final double scale;
  @override
  void paint(Canvas c, Size size) {
    final spacing = (26 * scale).clamp(14.0, 55.0);
    final dot = _fill(const Color(0x398ac7be));
    for (var x = origin.dx % spacing; x < size.width; x += spacing) {
      for (var y = origin.dy % spacing; y < size.height; y += spacing) {
        c.drawCircle(Offset(x, y), 1.2, dot);
      }
    }
  }

  @override
  bool shouldRepaint(DeskGrid old) =>
      old.origin != origin || old.scale != scale;
}

const _idle = Color(0xff9c9aae);

/// Mutes a machine's own colors, so off still looks like the same machine.
final _unpowered = Paint()
  ..colorFilter = const ColorFilter.matrix([
    .25, .36, .09, 0, 12, //
    .15, .46, .09, 0, 16,
    .15, .36, .19, 0, 24,
    0, 0, 0, .82, 0,
  ]);

/// An unplugged cable: both halves stay in their sockets with a clear gap
/// between their loose plugs.
void _drawUnplugged(Canvas c, List<Offset> points) {
  final metric = strokePath(points).computeMetrics().firstOrNull;
  if (metric == null) return;
  final gap = math.min(26.0, metric.length * .15);
  for (final (start, end, tip) in [
    (0.0, metric.length / 2 - gap, metric.length / 2 - gap),
    (metric.length / 2 + gap, metric.length, metric.length / 2 + gap),
  ]) {
    final half = metric.extractPath(start, end);
    c.drawPath(half, _line(const Color(0x40081c2a), 10));
    c.drawPath(half, _line(_idle, 5));
    final tangent = metric.getTangentForOffset(tip);
    if (tangent == null) continue;
    c.save();
    c.translate(tangent.position.dx, tangent.position.dy);
    c.rotate(math.atan2(tangent.vector.dy, tangent.vector.dx));
    if (start > 0) c.scale(-1, 1);
    // Drawn pointing into the gap.
    for (final y in [-3.0, 3.0]) {
      c.drawLine(Offset(6, y), Offset(12, y), _line(cream, 2));
    }
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-7, -7, 14, 14),
        const Radius.circular(4),
      ),
      _fill(cream),
    );
    c.restore();
  }
}

/// The off sign sits on the machine, so color is never the only clue.
void _drawPowerOff(Canvas c, Offset at) {
  c.drawCircle(at, 13, _fill(plum));
  c.drawCircle(at, 13, _line(_idle, 2));
  c.drawArc(
    Rect.fromCircle(center: at, radius: 6),
    -math.pi / 2 + .7,
    math.pi * 2 - 1.4,
    false,
    _line(cream, 2.4),
  );
  c.drawLine(
    at - const Offset(0, 7.5),
    at - const Offset(0, 1),
    _line(cream, 2.4),
  );
}

/// A frozen view of the current desk, also used to frame a take at the end.
class NetworkView {
  NetworkView(
    NetworkTake take, {
    String? moving,
    Offset? at,
    this.noteScale = 1,
  }) : devices = take.devices,
       notes = take.notes,
       cables = take.cables,
       ink = take.ink {
    if (moving == null || at == null) return;
    final d = devices[moving];
    if (d != null) {
      devices[moving] = (
        id: d.id,
        name: d.name,
        kind: d.kind,
        online: d.online,
        at: at,
      );
    } else {
      final i = notes.indexWhere((n) => n.id == moving);
      if (i >= 0) {
        notes[i] = (
          id: moving,
          at: at,
          text: notes[i].text,
          label: notes[i].label,
        );
      }
    }
  }
  final double noteScale;
  final Map<String, Device> devices;
  final List<DeskNote> notes;
  final List<Cable> cables;
  final Map<String, List<Offset>> ink;
  late final wires = {
    for (final line in cables)
      line.id: between(devices[line.a]!, devices[line.b]!),
  };
  Rect get bounds {
    Rect? box;
    void include(Rect r) {
      box = box?.expandToInclude(r) ?? r;
    }

    for (final d in devices.values) {
      include(
        Rect.fromCenter(
          center: d.at + const Offset(0, 16),
          width: 174,
          height: 130,
        ),
      );
    }
    for (final n in notes) {
      include(noteBounds(n, noteScale));
    }
    for (final points in [...ink.values, ...wires.values]) {
      include(strokePath(points).getBounds().inflate(6));
    }
    return box ?? const Rect.fromLTWH(-200, -120, 400, 240);
  }
}

Rect noteRect(Offset at) =>
    Rect.fromCenter(center: at, width: 176, height: 112);

// Keep the paper and its hit target the same size throughout a camera move.
// Text scaling changes the paper, while zoom moves the entire drawing.
TextPainter _noteText(DeskNote note, double scale) => TextPainter(
  text: TextSpan(
    text: note.text,
    style: TextStyle(
      color: note.label ? gold : plum,
      fontSize: (note.label ? 22 : 17) * scale,
      fontFamily: Study.hand,
      fontWeight: FontWeight.w700,
      height: 1.23,
    ),
  ),
  textAlign: TextAlign.center,
  textDirection: TextDirection.ltr,
)..layout(maxWidth: 154 * scale);

Rect noteBounds(DeskNote note, double scale) {
  final text = _noteText(note, scale);
  final bounds = Rect.fromCenter(
    center: note.at,
    width: note.label ? text.width + 20 : 176 * scale,
    height: math.max(note.label ? 44 : 112, text.height + 20),
  );
  text.dispose();
  return bounds;
}

class MatArt extends CustomPainter {
  MatArt(
    this.view,
    this.origin,
    this.scale, {
    this.path = const [],
    this.travel,
    this.highlight,
    this.target,
    this.pending = const [],
    this.wiring = false,
    this.hover,
    this.textScale = 1,
  }) : super(repaint: travel);
  final NetworkView view;
  final Offset origin;
  final double scale, textScale;
  final List<String> path;
  final Animation<double>? travel;
  final String? highlight, target, hover;
  final List<Offset> pending;
  final bool wiring;

  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.translate(origin.dx, origin.dy);
    c.scale(scale);
    for (final stroke in view.ink.values) {
      c.drawPath(strokePath(stroke), _line(cream, 3.4));
    }
    final flying = travel != null && travel!.isAnimating && path.length > 1;
    final step = flying ? travel!.value * 2 * (path.length - 1) : 0.0;
    final trip = [...path, ...path.reversed.skip(1)];
    final leg = math.min(step.floor(), trip.length - 2);
    final phase = step - leg;
    final returning = leg >= path.length - 1;
    final signal = returning ? mint : gold;
    for (final l in view.cables) {
      final points = view.wires[l.id]!;
      final live =
          l.enabled && view.devices[l.a]!.online && view.devices[l.b]!.online;
      final i = path.indexOf(l.a), j = path.indexOf(l.b);
      final lit = i >= 0 && j >= 0 && (i - j).abs() == 1;
      if (live) {
        final wire = strokePath(points);
        c.drawPath(wire, _line(const Color(0x58081c2a), 11));
        // Let the signal light each new link as it reaches the socket.
        final reached = !flying || math.min(i, j) < leg || returning;
        final traced = lit && reached;
        c.drawPath(wire, _line(traced ? gold : lilac, traced ? 8 : 5));
        if (flying &&
            lit &&
            (trip[leg] == l.a && trip[leg + 1] == l.b ||
                trip[leg] == l.b && trip[leg + 1] == l.a)) {
          final metric = wire.computeMetrics().firstOrNull;
          if (metric == null) continue;
          final progress = Curves.easeInOut.transform(phase.clamp(0, 1));
          final forward = l.a == trip[leg];
          final at = metric.length * (forward ? progress : 1 - progress);
          final trail = metric.extractPath(
            forward ? 0 : at,
            forward ? at : metric.length,
          );
          c.drawPath(trail, _line(signal.withValues(alpha: .21), 14));
          c.drawPath(trail, _line(signal, 6));
        }
      } else if (l.enabled) {
        // Plugged in, but a machine at one end is off: whole and unlit.
        final wire = strokePath(points);
        c.drawPath(wire, _line(const Color(0x40081c2a), 10));
        c.drawPath(wire, _line(const Color(0xff647f8c), 5));
      } else {
        _drawUnplugged(c, points);
      }
    }
    if (pending.isNotEmpty) {
      c.drawPath(
        strokePath(pending),
        _line(wiring ? gold : cream, wiring ? 5 : 3.4),
      );
    }
    for (final d in view.devices.values) {
      c.save();
      c.translate(d.at.dx, d.at.dy);
      if (flying && trip[leg] == d.id) {
        final pulse = math.sin(math.pi * math.min(1, phase * 2.5));
        c.scale(1 + .048 * pulse);
      }
      final active = highlight == d.id || target == d.id;
      if (active || hover == d.id) {
        c.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-79, -53, 158, 105),
            const Radius.circular(22),
          ),
          _fill(active ? const Color(0x28ffdc87) : const Color(0x1580eddf)),
        );
      }
      if (!d.online) {
        c.saveLayer(const Rect.fromLTWH(-80, -60, 160, 120), _unpowered);
      }
      c.drawOval(
        const Rect.fromLTWH(-52, 32, 104, 15),
        _fill(const Color(0x4010202e)),
      );
      PieceArt.draw(c, d.kind, on: d.online);
      if (!d.online) c.restore();
      for (final sign in [-1, 1]) {
        final p = Offset(d.kind.socket * sign, 0);
        c.drawCircle(p, 14, _fill(plum));
        c.drawCircle(
          p,
          10,
          _line(active ? gold : (d.online ? cream : _idle), 3.5),
        );
        if (active) c.drawCircle(p, 5, _fill(gold));
      }
      if (!d.online) _drawPowerOff(c, const Offset(40, -34));
      _text(
        c,
        d.online ? d.name : '${d.name} · off',
        const Offset(0, 51),
        d.online ? cream : const Color(0xffc3c0cc),
        19 * textScale,
        172,
      );
      c.restore();
    }
    for (final note in view.notes) {
      final rect = noteBounds(note, view.noteScale);
      if (!note.label) {
        c.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(9)),
          _fill(const Color(0xffffe7a9)),
        );
      }
      final text = _noteText(note, view.noteScale);
      text.paint(c, rect.center - Offset(text.width / 2, text.height / 2));
      text.dispose();
    }
    if (flying) {
      final i = leg;
      final line = view.cables.firstWhere(
        (l) =>
            l.a == trip[i] && l.b == trip[i + 1] ||
            l.b == trip[i] && l.a == trip[i + 1],
      );
      final metric = strokePath(
        view.wires[line.id]!,
      ).computeMetrics().firstOrNull;
      if (metric != null) {
        final u = Curves.easeInOut.transform(phase.clamp(0, 1));
        final t = line.a == trip[i] ? u : 1 - u;
        final p = metric.getTangentForOffset(metric.length * t)?.position;
        if (p != null) {
          c.translate(p.dx, p.dy);
          // Fold into a socket before emerging on the other side of a relay.
          c.scale(
            Curves.easeOut.transform(
              (math.min(phase, 1 - phase) * 6).clamp(0, 1),
            ),
          );
          final box = RRect.fromRectAndRadius(
            const Rect.fromLTWH(-17, -12, 34, 24),
            const Radius.circular(5),
          );
          c.drawRRect(box, _fill(signal));
          c.drawRRect(box, _line(plum, 2.5));
          c.drawPath(
            Path()
              ..moveTo(-15, -8)
              ..lineTo(0, 2)
              ..lineTo(15, -8),
            _line(plum, 2.5),
          );
        }
      }
    }
    c.restore();
  }

  void _text(
    Canvas c,
    String label,
    Offset p,
    Color color,
    double font,
    double width, {
    int lines = 1,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          color: color,
          fontSize: font,
          fontFamily: lines == 1 ? Study.reading : Study.hand,
          fontWeight: FontWeight.w700,
          height: 1.23,
        ),
      ),
      maxLines: lines,
      textAlign: TextAlign.center,
      ellipsis: '…',
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: width);
    painter.paint(c, p - Offset(painter.width / 2, 0));
    painter.dispose();
  }

  @override
  bool shouldRepaint(MatArt old) => true;
}
