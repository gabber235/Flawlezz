// TCP slow start, rebuilt from docs/rewrite/design/tcp-slow-start.html with
// the kit only, the way a tutor program would write it: a spec of parts and
// inputs, and a scene function of the view.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../visual_kit.dart';

const _rounds = 10;

/// The window (segments sent) in each round trip for a slow start threshold:
/// it doubles until the threshold, then grows by one.
List<int> slowStartWindows(int threshold, {int rounds = _rounds}) {
  final w = <int>[];
  var c = 1;
  for (var i = 0; i < rounds; i++) {
    w.add(c);
    c = c < threshold ? math.min(c * 2, math.max(threshold, c + 1)) : c + 1;
  }
  return w;
}

final tcpSlowStart = VisualSpec(
  title: 'TCP slow start',
  inputs: const [
    InputSpec(
      'threshold',
      min: 2,
      max: 36,
      initial: 16,
      step: 1,
      label: 'slow start threshold',
    ),
  ],
  parts: [
    for (var i = 0; i < _rounds; i++)
      StepPart(
        'Round trip ${i + 1}',
        seconds: _sendLag + 2 * _flight,
        replayOnGrab: true,
      ),
  ],
);

const _sendLag = 1.1, _flight = 1.5;

String _caption(List<int> w, int r, int threshold) {
  final v = w[r];
  if (r == 0) return 'Round 1: one segment, one acknowledgement back';
  if (v <= threshold && w[r - 1] * 2 == v) {
    return 'Round ${r + 1}: every acknowledgement doubles the window, $v now';
  }
  return 'Round ${r + 1}: past the threshold, one more each round, $v now';
}

Widget tcpSlowStartScene(SceneView v) => v.compact ? _compact(v) : _full(v);

/// The two machines and the glass tube between them.
class _Rig {
  _Rig(this.ds, this.laptop, this.server);
  final double ds;

  /// Top left of the laptop and of the server.
  final Offset laptop, server;

  Size get laptopSize => Size(124 * ds, 90 * ds);
  Size get serverSize => Size(100 * ds, 112 * ds);

  Offset get _a => laptop + Offset(128 * ds, 50 * ds);
  Offset get _b => Offset(server.dx - 4 * ds, laptop.dy + 45 * ds);

  SketchPath get tube {
    final a = _a, b = _b, d = b.dx - a.dx;
    return SketchPath.cubic(
      a,
      Offset(a.dx + d * .31, a.dy - 44 * ds),
      Offset(a.dx + d * .67, a.dy - 44 * ds),
      b,
    );
  }

  SketchPath get lane => tube.shifted(Offset(0, -5 * ds));
  SketchPath get back => tube.reversed.shifted(Offset(0, 17 * ds));
}

List<Shape> _rigShapes(
  _Rig r,
  StagePalette p,
  double t, {
  required bool night,
}) {
  final ds = r.ds, l = r.laptop, s = r.server;
  final tube = r.tube;
  Offset lp(double x, double y) => l + Offset(x * ds, y * ds);
  Offset sp(double x, double y) => s + Offset(x * ds, y * ds);
  return [
    // The glass tube, drawn first so the machines sit in front of its ends:
    // a soft shadow, a faint body, bright rims and a highlight.
    if (night)
      Shape.path(
        tube.shifted(Offset(0, 6 * ds)),
        stroke: const Color(0x40000000),
        strokeWidth: 62 * ds,
      ),
    Shape.path(
      tube,
      stroke: night ? const Color(0x12FFFFFF) : const Color(0x8CE4F2FF),
      strokeWidth: 58 * ds,
      shadow: true,
    ),
    Shape.path(
      tube.shifted(Offset(0, -26 * ds)),
      stroke: Color.fromRGBO(255, 255, 255, night ? .28 : .95),
      strokeWidth: 2 * ds,
    ),
    Shape.path(
      tube.shifted(Offset(0, 27 * ds)),
      stroke: Color.fromRGBO(255, 255, 255, night ? .12 : .7),
      strokeWidth: 1.5 * ds,
    ),
    Shape.path(
      tube.shifted(Offset(0, -19 * ds)),
      stroke: Color.fromRGBO(255, 255, 255, night ? .1 : .6),
      strokeWidth: 5 * ds,
    ),
    // Contact shadows.
    Shape.oval(lp(62, 96), 72 * ds, 8 * ds, fill: Fill.solid(p.shade)),
    Shape.oval(sp(50, 118), 62 * ds, 8 * ds, fill: Fill.solid(p.shade)),
    // Laptop: lid, screen, glare, base.
    Shape.box(
      Rect.fromPoints(lp(8, 0), lp(116, 72)),
      radius: 9 * ds,
      fill: Fill.vertical(p.body, Color.lerp(p.body, p.bodyShade, .5)!),
      shadow: true,
    ),
    Shape.box(
      Rect.fromPoints(lp(15, 7), lp(109, 65)),
      radius: 5 * ds,
      fill: Fill.vertical(
        p.screen,
        Color.lerp(p.screen, const Color(0xFF000000), .25)!,
      ),
    ),
    Shape.box(
      Rect.fromPoints(lp(15, 7), lp(109, 29)),
      radius: 5 * ds,
      fill: Fill.solid(const Color(0x14FFFFFF)),
    ),
    Shape.polygon(
      [lp(0, 76), lp(124, 76), lp(116, 90), lp(8, 90)],
      fill: Fill.vertical(p.bodyShade, Color.lerp(p.bodyShade, p.screen, .12)!),
      shadow: true,
    ),
    Shape.line(
      lp(0, 76),
      lp(124, 76),
      stroke: const Color(0xFFFFFFFF),
      strokeWidth: 2 * ds,
    ),
    // Server: body, light edge, drive bays, status lights.
    Shape.box(
      Rect.fromPoints(sp(8, 0), sp(92, 112)),
      radius: 12 * ds,
      fill: Fill.horizontal(p.body, Color.lerp(p.body, p.bodyShade, .7)!),
      shadow: true,
    ),
    Shape.box(
      Rect.fromPoints(sp(8, 0), sp(22, 112)),
      radius: 7 * ds,
      fill: Fill.solid(const Color(0x80FFFFFF)),
    ),
    for (final y in [16.0, 40.0, 64.0])
      Shape.box(
        Rect.fromPoints(sp(24, y), sp(76, y + 14)),
        radius: 5 * ds,
        fill: Fill.solid(p.screen),
      ),
    for (final (i, y) in [23.0, 47.0, 71.0].indexed)
      Shape.circle(
        sp(68, y),
        3 * ds,
        fill: Fill.solid(p.mint),
        opacity: Ambient.flicker(t, i),
        glow: 4 * ds,
      ),
    Shape.box(
      Rect.fromPoints(sp(24, 90), sp(76, 94)),
      radius: 2 * ds,
      fill: Fill.solid(p.bodyShade),
    ),
  ];
}

/// Packets out along the lane and acknowledgements back, for a window of [n].
List<Shape> _packets(
  _Rig r,
  StagePalette p,
  int n,
  double t, {
  required bool still,
}) {
  final k = math.min(n, 24), ds = r.ds;
  final lane = r.lane, back = r.back;
  final out = <Shape>[];
  for (var i = 0; i < k; i++) {
    final off = ((i % 3) - 1) * 8.0 * ds;
    Offset pos;
    if (still) {
      pos = lane.at((i + 1) / (k + 1)) + Offset(0, off);
    } else {
      final f = (t - i * (_sendLag / k)) / _flight;
      if (f < 0 || f >= 2) continue;
      if (f >= 1) {
        final q = back.at(f - 1) + Offset(0, off / 2);
        out.add(
          Shape.circle(
            q,
            5 * ds,
            fill: Fill.solid(p.mint),
            glow: 6 * ds,
            stroke: p.isNight ? null : p.mintInk,
            strokeWidth: 1,
          ),
        );
        continue;
      }
      final e = f < .5 ? 2 * f * f : 1 - math.pow(-2 * f + 2, 2) / 2;
      pos = lane.at(e) + Offset(0, off);
    }
    if (p.isNight) {
      out.add(
        Shape.circle(
          pos,
          16 * ds,
          fill: Fill.radial(p.gold.withValues(alpha: .85)),
        ),
      );
    }
    out.add(
      Shape.box(
        Rect.fromCenter(center: pos, width: 18 * ds, height: 12 * ds),
        radius: 6 * ds,
        fill: Fill.vertical(p.goldLight, p.gold),
        stroke: p.isNight ? null : p.goldDeep,
        strokeWidth: 1.2,
        glow: 3 * ds,
        shadow: true,
      ),
    );
  }
  return out;
}

Widget _full(SceneView v) {
  final p = v.palette, lay = v.layout, c = v.controller;
  final night = p.isNight;
  final threshold = v.input('threshold').round();
  final w = slowStartWindows(threshold);
  final r = v.part;
  final bottom = lay.contentBottom;
  // Top to bottom: the caption, the machines and their tube, the ground with
  // a terrace per round trip. Short stages (phones) shrink the machines first.
  final ds = (bottom / 534).clamp(.72, 1.12);
  final devBottom = math.max(66 + 112 * ds, bottom * .45);
  final horizon = devBottom + 22 * ds;
  final left = lay.left, right = lay.right;
  final rig = _Rig(
    ds,
    Offset(left + 8, devBottom - 90 * ds),
    Offset(right - 8 - 92 * ds, devBottom - 112 * ds),
  );

  // Terraces: one column per round trip, standing on the ground.
  final x0 = left + 4, x1 = right - 84;
  final cw = (x1 - x0) / _rounds, bw = math.min(cw - 12, 92.0);
  final base = bottom - 40;
  final maxH = base - (devBottom + 30 * ds + 52);
  // The scale fits the tallest window at this threshold, so a drag reshapes
  // the whole row.
  final peak = math.max(24, w.reduce(math.max)) * 1.12;
  double yOf(num value) => base - value / peak * maxH;
  final grow = v.reducedMotion
      ? 1.0
      : Curves.easeOutBack.transform((v.partTime / .7).clamp(0, 1));

  final terraces = <Shape>[];
  final labels = <Widget>[];
  final taps = <Widget>[];
  for (var i = 0; i < _rounds; i++) {
    final now = i == r, future = i > r;
    final prev = i == 0 ? 0 : w[i - 1];
    final shown = now ? prev + (w[i] - prev) * grow : w[i].toDouble();
    final x = x0 + i * cw + (cw - bw) / 2;
    final top = yOf(shown);
    terraces.addAll([
      Shape.box(
        Rect.fromLTRB(x, top, x + bw, base + 8),
        radius: 10,
        fill: now
            ? Fill.vertical(p.goldLight, p.goldDeep)
            : future && !night
            ? Fill.solid(p.indigo.withValues(alpha: .14))
            : Fill.vertical(p.indigo, p.indigoDeep),
        stroke: future && !night ? p.indigo.withValues(alpha: .5) : null,
        dash: future && !night ? const [6, 5] : null,
        opacity: future && night ? .28 : 1,
        shadow: !future,
        glow: now ? 7 : 0,
      ),
      if (!future)
        Shape.box(
          Rect.fromLTWH(x, top, bw, 5),
          radius: 2.5,
          fill: const Fill.solid(Color(0xFFFFFFFF)),
          opacity: .35,
        ),
    ]);
    labels
      ..add(
        SceneText(
          '${w[i]}',
          x: x + bw / 2,
          y: top - 10,
          anchor: Alignment.bottomCenter,
          role: TextRole.value,
          color: now ? p.goldInk : (night ? const Color(0xFFD9D6FF) : p.ink),
          opacity: future ? .35 : 1,
        ),
      )
      ..add(
        SceneText(
          'RTT ${i + 1}',
          x: x + bw / 2,
          y: base + 22,
          role: TextRole.note,
        ),
      );
    taps.add(
      Positioned(
        left: x,
        top: top - 24,
        width: bw,
        height: base + 8 - top + 24,
        child: Semantics(
          button: true,
          label: 'Go to round trip ${i + 1}',
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: () => c.seek(i),
              behavior: HitTestBehavior.opaque,
            ),
          ),
        ),
      ),
    );
  }

  final ty = yOf(threshold);
  final gx = x1 + 46;
  return Stack(
    children: [
      Landscape(horizon: horizon),
      Sketch([
        ..._rigShapes(rig, p, v.ambient, night: night),
        ..._packets(rig, p, w[r], v.partTime, still: v.reducedMotion),
        ...terraces,
        Shape.line(
          Offset(x0 - 6, ty),
          Offset(gx - 22, ty),
          stroke: p.coral,
          strokeWidth: 2.5,
          dash: const [8, 7],
          glow: 3,
        ),
      ]),
      SceneText(
        '${w[r]}',
        x: rig.laptop.dx + 62 * ds,
        y: rig.laptop.dy + 37 * ds,
        role: TextRole.big,
        color: p.gold,
        halo: false,
        size: 30 * ds,
      ),
      SceneText(
        'segments sent this round',
        x: rig.laptop.dx + 4,
        y: devBottom + 30 * ds,
        anchor: Alignment.topLeft,
        role: TextRole.label,
      ),
      SceneText(
        _caption(w, r, threshold),
        x: lay.width / 2,
        y: 24,
        anchor: Alignment.topCenter,
        role: TextRole.caption,
        maxWidth: right - left,
        maxLines: 2,
      ),
      ...labels,
      ...taps,
      SceneText(
        'threshold',
        x: gx,
        y: ty + 20,
        anchor: Alignment.topCenter,
        role: TextRole.note,
        color: p.coralInk,
      ),
      Grabbable(
        id: 'threshold',
        rule: GrabRule.line(
          input: 'threshold',
          from: Offset(gx, yOf(2)),
          to: Offset(gx, yOf(36)),
        ),
        x: gx,
        y: ty,
        hint: 'drag',
        hintOffset: const Offset(0, -20),
        ring: p.coral,
        ringRadius: 22,
        child: _Grip(value: threshold, palette: p),
      ),
    ],
  );
}

/// The threshold grip: a coral pill with the value in it.
class _Grip extends StatelessWidget {
  const _Grip({required this.value, required this.palette});
  final int value;
  final StagePalette palette;

  @override
  Widget build(BuildContext context) => Container(
    width: 44,
    height: 28,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      // A lighter coral by day keeps the number on it readable.
      color: palette.isNight
          ? palette.coral
          : Color.lerp(palette.coral, const Color(0xFFFFFFFF), .2),
      borderRadius: BorderRadius.circular(14),
      boxShadow: [
        BoxShadow(
          color: palette.coral.withValues(alpha: .45 * palette.glow),
          blurRadius: 12,
        ),
        if (palette.dropShadow)
          BoxShadow(
            color: palette.shade,
            blurRadius: 8,
            offset: const Offset(2, 4),
          ),
      ],
    ),
    child: Text(
      '$value',
      style: StageType.value.copyWith(fontSize: 15, color: palette.onGold),
    ),
  );
}

/// The chat object: the two machines and the tube, packets drifting across,
/// and a row of small terraces that double.
Widget _compact(SceneView v) {
  final p = v.palette, lay = v.layout;
  final night = p.isNight;
  const ds = .95;
  final horizon = lay.height * .64;
  final devBottom = horizon - 40;
  final rig = _Rig(
    ds,
    Offset(lay.left, devBottom - 90 * ds),
    Offset(lay.right - 92 * ds, devBottom - 112 * ds),
  );
  final lane = rig.lane;
  final t = v.ambient;
  final drift = <Shape>[
    for (var i = 0; i < 3; i++)
      if (!v.reducedMotion || i == 1) ...[
        if (night)
          Shape.circle(
            lane.at(v.reducedMotion ? .5 : ((t / 5 + i / 3) % 1)),
            15 * ds,
            fill: Fill.radial(p.gold.withValues(alpha: .8)),
          ),
        Shape.box(
          Rect.fromCenter(
            center: lane.at(v.reducedMotion ? .5 : ((t / 5 + i / 3) % 1)),
            width: 17 * ds,
            height: 11 * ds,
          ),
          radius: 5.5 * ds,
          fill: Fill.vertical(p.goldLight, p.gold),
          stroke: night ? null : p.goldDeep,
          strokeWidth: 1.2,
          shadow: true,
        ),
      ],
  ];
  final steps = [1, 2, 4, 8, 16];
  final cw = 30.0, gap = 10.0;
  final total = steps.length * cw + (steps.length - 1) * gap;
  final sx = lay.width / 2 - total / 2, base = lay.height - 22;
  return Stack(
    children: [
      Landscape(horizon: horizon),
      Sketch([
        ..._rigShapes(rig, p, t, night: night),
        ...drift,
        for (final (i, s) in steps.indexed)
          Shape.box(
            Rect.fromLTRB(
              sx + i * (cw + gap),
              base - 6 - s * 3.6,
              sx + i * (cw + gap) + cw,
              base + 8,
            ),
            radius: 7,
            fill: i == steps.length - 1
                ? Fill.vertical(p.goldLight, p.goldDeep)
                : Fill.vertical(p.indigo, p.indigoDeep),
            shadow: true,
          ),
      ]),
    ],
  );
}
