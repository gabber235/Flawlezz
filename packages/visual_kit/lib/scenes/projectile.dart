// Projectile motion, rebuilt from docs/rewrite/design/projectile.html with the
// kit only. A launcher on a meadow; the learner drags the gold arrow (tilt
// aims, length is speed). The arrow spans a box of "across" and "up"; the
// range is 2 x across x up / g, so the box is the rule. The paired angle
// (90 minus the angle) flies as a ghost with the same box turned on its side.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../visual_kit.dart';

const _g = 9.8, _vMin = 10.0, _vMax = 28.0;

/// Physics seconds per scene second: the flight plays a little fast.
const _timeScale = 1.25;
const _land = .5, _hold = 1.1;

double _rad(num d) => d * math.pi / 180;
double range(num a, num s) => s * s * math.sin(2 * _rad(a)) / _g;
double flightTime(num a, num s) => 2 * s * math.sin(_rad(a)) / _g;
Offset _pos(num a, num s, double t) => Offset(
  s * math.cos(_rad(a)) * t,
  s * math.sin(_rad(a)) * t - _g * t * t / 2,
);

typedef _Throw = ({String name, double a, double s});

const List<_Throw> _tour = [
  (name: 'A low throw', a: 20, s: 23),
  (name: 'Closer to 45°', a: 35, s: 23),
  (name: 'Right at 45°', a: 45, s: 23),
  (name: 'Throw harder', a: 45, s: 28),
  (name: 'Steep and flat', a: 15, s: 28),
];

double _settle(int i) => i == 0 ? 2.2 : 1.5;

/// The longest flight of the ball and its paired ghost, in scene seconds.
double _flightSeconds(num a, num s) =>
    math.max(flightTime(a, s), a == 45 ? 0 : flightTime(90 - a, s)) /
    _timeScale;

final projectile = VisualSpec(
  title: 'Projectile motion',
  inputs: const [
    InputSpec(
      'angle',
      min: 5,
      max: 85,
      initial: 30,
      step: 1,
      label: 'launch angle in degrees',
    ),
    InputSpec(
      'speed',
      min: _vMin,
      max: _vMax,
      initial: 24,
      step: 1,
      label: 'launch speed in metres per second',
    ),
  ],
  parts: [
    for (final (i, t) in _tour.indexed)
      StepPart(
        t.name,
        seconds: _settle(i) + _flightSeconds(t.a, t.s) + _land + _hold,
        inputs: {'angle': t.a, 'speed': t.s},
        settle: _settle(i),
        replayOnGrab: true,
      ),
  ],
  partSeconds: (i, input) =>
      _settle(i) +
      _flightSeconds(input('angle').round(), input('speed').round()) +
      _land +
      _hold,
);

Widget projectileScene(SceneView v) => v.compact ? _compact(v) : _full(v);

/// Where things go: the ground line, the launcher, metres to units.
class _Field {
  _Field(StageLayout lay) {
    final w = lay.width, h = lay.height;
    g0 = math.max(h * .55, lay.contentBottom - (h < 480 ? 44 : 50));
    x0 = math.max(lay.left, w * .1);
    final rm = _vMax * _vMax / _g;
    sc = math.min(
      (math.min(w * .93, lay.right) - x0) / rm,
      (g0 - (h < 480 ? h * .15 : math.max(96, h * .23))) /
          (rm * (h < 480 ? .4 : .5)),
    );
    arm = math.min(math.min(w * .24, 230), g0 - h * .3);
    launcher = math.max(3.4 * sc, math.min(34, w * .04));
  }

  late final double g0, x0, sc, arm, launcher;

  Offset at(Offset metres) =>
      Offset(x0 + metres.dx * sc, g0 - math.max(0, metres.dy) * sc);

  SketchPath arc(num a, num s, [double? until]) {
    final t = math.min(until ?? flightTime(a, s), flightTime(a, s));
    return SketchPath.points([
      for (var i = 0; i <= 56; i++) at(_pos(a, s, t * i / 56)),
    ]);
  }
}

/// A landing flag: where the ball came down and every angle that landed there.
class _Flag {
  _Flag(this.metres, this.angles, {this.born});
  final double metres;
  final List<int> angles;

  /// Scene seconds since it landed in this part, or null when it came from an earlier part.
  final double? born;
}

List<_Flag> _addFlag(
  List<_Flag> flags,
  double metres,
  int angle, {
  double? born,
}) {
  final same = flags.indexWhere((f) => (f.metres - metres).abs() < .6);
  if (same < 0) {
    return [
      ...flags,
      _Flag(metres, [angle], born: born),
    ];
  }
  final f = flags[same];
  return [
    for (final (i, x) in flags.indexed)
      if (i == same)
        _Flag(
          f.metres,
          {...f.angles, angle}.toList()..sort(),
          born: f.born ?? born,
        )
      else
        x,
  ];
}

String _list(List<int> angles) {
  final a = [for (final x in angles) '$x°'];
  return a.length == 1
      ? a.first
      : '${a.sublist(0, a.length - 1).join(', ')} and ${a.last}';
}

Widget _full(SceneView v) {
  final p = v.palette, lay = v.layout, c = v.controller;
  final night = p.isNight;
  final f = _Field(lay);
  final w = lay.width;
  final i = v.part;

  final angle = v.input('angle'), speed = v.input('speed');
  final a = angle.round(), s = speed.round(), pair = 90 - a, ghost = a != 45;
  final grabbing = v.grabbing('aim');
  final settle = _settle(i);
  final flying = !grabbing && v.partTime >= settle;
  final tf = v.reducedMotion ? 1e9 : (v.partTime - settle) * _timeScale;
  final tA = flightTime(a, s), tG = flightTime(pair, s);
  final landedA = flying && tf >= tA, landedG = flying && ghost && tf >= tG;

  // Flags and faint arcs that earlier parts left behind, then this part's landings.
  var flags = <_Flag>[];
  final pastArcs = <SketchPath>[];
  for (final t in _tour.take(i)) {
    flags = _addFlag(flags, range(t.a, t.s), t.a.round());
    pastArcs.add(f.arc(t.a, t.s));
    if (t.a != 45) {
      flags = _addFlag(flags, range(t.a, t.s), (90 - t.a).round());
      pastArcs.add(f.arc(90 - t.a, t.s));
    }
  }
  final r = range(a, s);
  if (landedA) flags = _addFlag(flags, r, a, born: (tf - tA) / _timeScale);
  if (landedG) flags = _addFlag(flags, r, pair, born: (tf - tG) / _timeScale);
  if (flags.length > 4) flags = flags.sublist(flags.length - 4);

  // The aim: arrow, box, ghost box.
  final arm = f.arm * speed / _vMax;
  final cs = math.cos(_rad(angle)), sn = math.sin(_rad(angle));
  final pivot = Offset(f.x0, f.g0);
  final tip = pivot + Offset(arm * cs, -arm * sn);
  final gTip =
      pivot +
      Offset(
        arm * math.cos(_rad(90 - angle)),
        -arm * math.sin(_rad(90 - angle)),
      );
  final rl = f.launcher, bl = rl * 1.8, bw = rl * .72;

  List<Shape> barrel(double deg, Fill fill, {double opacity = 1}) => [
    Shape.box(
      Rect.fromLTWH(f.x0 - bw * .2, f.g0 - bw / 2, bl, bw),
      radius: bw / 2,
      fill: fill,
      opacity: opacity,
      turn: -_rad(deg),
      pivot: pivot,
      shadow: opacity == 1,
    ),
    if (opacity == 1)
      Shape.box(
        Rect.fromLTWH(
          f.x0 + bw * .2,
          f.g0 - bw / 2 + bw * .14,
          bl - bw * .6,
          bw * .22,
        ),
        radius: bw * .11,
        fill: const Fill.solid(Color(0x8CFFFFFF)),
        turn: -_rad(deg),
        pivot: pivot,
      ),
    Shape.box(
      Rect.fromLTWH(f.x0 + bl - bw * .75, f.g0 - bw * .62, bw * .5, bw * 1.24),
      radius: bw * .2,
      fill: fill,
      opacity: opacity,
      stroke: const Color(0x40211F63),
      strokeWidth: 1,
      turn: -_rad(deg),
      pivot: pivot,
    ),
  ];

  final dome = SketchPath.points([
    for (var k = 0; k <= 24; k++)
      pivot +
          Offset(
            -rl * math.cos(math.pi * k / 24),
            -rl * math.sin(math.pi * k / 24),
          ),
  ]);
  final speedArc = SketchPath.points([
    for (var k = 0; k <= 24; k++)
      pivot +
          Offset(
            arm * math.cos(math.pi / 2 * k / 24),
            -arm * math.sin(math.pi / 2 * k / 24),
          ),
  ]);

  // The flight.
  final shapes = <Shape>[];
  for (final (k, arc) in pastArcs.indexed) {
    shapes.add(
      Shape.path(arc, stroke: p.mint, strokeWidth: 2, opacity: .1 + .06 * k),
    );
  }

  // The limit: the furthest any angle reaches at this speed.
  final lm = f.at(Offset(s * s / _g, 0)).dx;
  shapes.addAll([
    if (night)
      Shape.oval(
        Offset(lm, f.g0),
        34,
        8,
        fill: Fill.radial(p.coral.withValues(alpha: .55)),
      ),
    Shape.line(
      Offset(lm, f.g0),
      Offset(lm, f.g0 - 30),
      stroke: p.coral,
      strokeWidth: 2.5,
      dash: const [5, 5],
    ),
    Shape.polygon([
      Offset(lm, f.g0 - 6),
      Offset(lm + 6, f.g0),
      Offset(lm, f.g0 + 6),
      Offset(lm - 6, f.g0),
    ], fill: Fill.solid(p.coral)),
  ]);

  final inkLine = night ? const Color(0xFFFFFFFF) : p.ink;
  shapes.addAll([
    Shape.line(
      pivot,
      pivot + Offset(f.arm * 1.08 * math.sqrt1_2, -f.arm * 1.08 * math.sqrt1_2),
      stroke: inkLine.withValues(alpha: .18),
      strokeWidth: 1.5,
      dash: const [2, 6],
    ),
    Shape.path(
      speedArc,
      stroke: p.lilac.withValues(alpha: night ? .3 : .55),
      strokeWidth: 1.5,
      dash: const [3, 5],
    ),
    if (ghost)
      Shape.box(
        Rect.fromPoints(pivot, gTip),
        fill: Fill.solid(p.lilac.withValues(alpha: .06)),
        stroke: p.lilac.withValues(alpha: .6),
        strokeWidth: 1.5,
        dash: const [5, 4],
      ),
    Shape.box(
      Rect.fromPoints(pivot, tip),
      fill: Fill.vertical(
        p.gold.withValues(alpha: night ? .2 : .3),
        p.gold.withValues(alpha: .05),
      ),
      stroke: p.gold.withValues(alpha: night ? .75 : 1),
      strokeWidth: 1.8,
    ),
  ]);

  if (grabbing) {
    shapes.add(
      Shape.path(
        f.arc(a, s),
        stroke: p.gold.withValues(alpha: .85),
        strokeWidth: 2.5,
        dash: const [1, 7],
      ),
    );
    if (ghost) {
      shapes.add(
        Shape.path(
          f.arc(pair, s),
          stroke: p.lilac.withValues(alpha: .7),
          strokeWidth: 2,
          dash: const [1, 7],
        ),
      );
    }
  }

  if (flying) {
    final trailA = f.arc(a, s, tf);
    shapes.addAll([
      if (ghost)
        Shape.path(
          f.arc(pair, s, tf),
          stroke: p.lilac.withValues(alpha: .75),
          strokeWidth: 2.5,
          dash: const [6, 5],
        ),
      Shape.path(trailA, stroke: p.gold, strokeWidth: 3, glow: 8),
    ]);
    void ball(num ang, double t, double total, {required bool isGhost}) {
      if (t >= total) return;
      final m = _pos(ang, s, t);
      final at = f.at(m);
      final hf = math.min(1.0, m.dy / (_vMax * _vMax / (2 * _g)));
      shapes.add(
        Shape.oval(
          Offset(at.dx, f.g0 + 2),
          (1.6 - hf) * 1.4 * f.sc,
          (1.6 - hf) * .35 * f.sc,
          fill: Fill.solid(
            p.shade.withValues(alpha: (.45 - .25 * hf) * (night ? 1 : .8)),
          ),
        ),
      );
      if (isGhost) {
        shapes.add(
          Shape.circle(
            at,
            1.1 * f.sc,
            fill: Fill.solid(p.lilac.withValues(alpha: .35)),
            stroke: p.body,
            strokeWidth: 1.5,
            dash: const [3, 2.5],
          ),
        );
      } else {
        shapes.addAll([
          if (night)
            Shape.circle(
              at,
              math.max(22, 3.4 * f.sc),
              fill: Fill.radial(p.gold.withValues(alpha: .95)),
            ),
          Shape.circle(
            at,
            1.1 * f.sc,
            fill: Fill.vertical(p.goldLight, p.goldDeep),
            glow: 6,
            shadow: true,
          ),
          Shape.circle(
            at + Offset(-.35 * f.sc, -.35 * f.sc),
            .35 * f.sc,
            fill: const Fill.solid(Color(0xB3FFFFFF)),
          ),
        ]);
      }
    }

    if (ghost) ball(pair, tf, tG, isGhost: true);
    ball(a, tf, tA, isGhost: false);

    // Dust where a ball lands, and a mint ring spreading out.
    if (!v.reducedMotion) {
      for (final (t0, seed) in [(tA, 1), if (ghost) (tG, 2)]) {
        final age = (tf - t0) / _timeScale;
        if (age < 0 || age > .8) continue;
        final x = f.at(Offset(r, 0)).dx;
        final rnd = math.Random(seed);
        for (var k = 0; k < 9; k++) {
          final vx = (rnd.nextDouble() - .5) * 90,
              vy = -(30 + rnd.nextDouble() * 60),
              rr = 1.5 + rnd.nextDouble() * 2.5;
          shapes.add(
            Shape.circle(
              Offset(
                x + vx * age,
                math.min(f.g0, f.g0 + vy * age + 120 * age * age),
              ),
              rr * (1 + age),
              fill: Fill.solid(p.bodyShade),
              opacity: .7 * (1 - age / .8),
            ),
          );
        }
        if (seed == 1) {
          shapes.add(
            Shape.oval(
              Offset(x, f.g0),
              8 + 46 * age / .8,
              2 + 9 * age / .8,
              stroke: p.mint,
              strokeWidth: 2,
              opacity: 1 - age / .8,
            ),
          );
        }
      }
    }
  }

  // The launcher, the ghost barrel and the arrow on top.
  final hd = 13.0, hw = 9.0;
  shapes.addAll([
    if (ghost) ...barrel(90 - angle, Fill.solid(p.lilac), opacity: .35),
    Shape.oval(
      pivot + const Offset(0, 2),
      rl * 1.6,
      rl * .28,
      fill: Fill.solid(p.shade),
    ),
    ...barrel(angle, Fill.vertical(const Color(0xFFFFFFFF), p.lilac)),
    Shape.path(
      dome,
      closed: true,
      fill: Fill.vertical(
        p.body,
        night ? const Color(0xFF8F8BD6) : const Color(0xFFB4B0EA),
      ),
      shadow: true,
    ),
    Shape.path(
      SketchPath.points([
        for (var k = 0; k <= 12; k++)
          pivot +
              Offset(
                -rl * .8 * math.cos(math.pi * (.2 + .35 * k / 12)),
                -rl * .8 * math.sin(math.pi * (.2 + .35 * k / 12)),
              ),
      ]),
      stroke: const Color(0xB3FFFFFF),
      strokeWidth: rl * .13,
    ),
    for (final fx in [-.55, 0.0, .55])
      Shape.circle(
        pivot + Offset(rl * fx, -rl * .25),
        rl * .07,
        fill: Fill.solid(p.indigoDeep),
      ),
    Shape.box(
      Rect.fromLTWH(f.x0 - rl * 1.15, f.g0 - rl * .1, rl * 2.3, rl * .2),
      radius: rl * .1,
      fill: Fill.solid(p.bodyShade),
    ),
    Shape.line(
      pivot,
      tip,
      stroke: p.gold.withValues(alpha: .25),
      strokeWidth: 12,
    ),
    Shape.line(pivot, tip, stroke: p.gold, strokeWidth: 4, glow: 4),
    Shape.polygon(
      [
        tip + Offset(cs * hd, -sn * hd),
        tip + Offset(-cs * hd * .5 + sn * hw, sn * hd * .5 + cs * hw),
        tip + Offset(-cs * hd * .5 - sn * hw, sn * hd * .5 - cs * hw),
      ],
      fill: Fill.solid(p.gold),
      shadow: true,
    ),
  ]);

  // Flags, staggered in height when close together.
  final best = flags.isEmpty
      ? 0.0
      : flags.map((x) => x.metres).reduce(math.max);
  final flagWidgets = <Widget>[];
  var px = -1e9, level = 0;
  for (final fl in [...flags]..sort((x, y) => x.metres.compareTo(y.metres))) {
    final x = f.at(Offset(fl.metres, 0)).dx;
    level = x - px < 78 ? (level + 1) % 2 : 0;
    px = x;
    final born = fl.born;
    final rise = born == null || v.reducedMotion
        ? 1.0
        : Curves.easeOutBack.transform((born / .6).clamp(0, 1));
    final hgt = (44 + level * 40) * rise;
    final isBest = fl.metres == best;
    final flip = x > w - 120;
    final sg = flip ? -1.0 : 1.0;
    final opacity = isBest ? 1.0 : .5;
    final top = f.g0 - hgt;
    shapes.addAll([
      if (isBest && night)
        Shape.oval(
          Offset(x, f.g0),
          30,
          7,
          fill: Fill.radial(p.mint.withValues(alpha: .5)),
        ),
      Shape.line(
        Offset(x, f.g0),
        Offset(x, top),
        stroke: night ? const Color(0xFFD9FFF1) : p.mintInk,
        strokeWidth: 2,
        opacity: opacity,
      ),
      Shape.polygon(
        [
          Offset(x, top),
          Offset(x + sg * 28, top),
          Offset(x + sg * 21, top + 8),
          Offset(x + sg * 28, top + 16),
          Offset(x, top + 16),
        ],
        fill: Fill.solid(p.mint),
        opacity: opacity,
        shadow: true,
      ),
    ]);
    if (rise > .6) {
      flagWidgets
        ..add(
          SceneText(
            '${fl.metres.round()} m',
            x: x + sg * 2,
            y: top - 6,
            anchor: flip ? Alignment.bottomRight : Alignment.bottomLeft,
            role: TextRole.value,
            size: 17,
            color: p.mintInk,
            opacity: opacity,
          ),
        )
        ..add(
          SceneText(
            _list(fl.angles),
            x: x + sg * 34,
            y: top + 8,
            anchor: flip ? Alignment.centerRight : Alignment.centerLeft,
            role: TextRole.note,
            color: night ? const Color(0xFFBFF5E3) : p.mintInk,
            opacity: opacity,
          ),
        );
    }
  }

  // Distance stakes along the ground.
  final stakeStep = 10 * f.sc < 46 ? 20 : 10;
  final stakes = <Widget>[];
  for (
    var m = stakeStep;
    f.at(Offset(m.toDouble(), 0)).dx < w - 30;
    m += stakeStep
  ) {
    final x = f.at(Offset(m.toDouble(), 0)).dx;
    shapes.add(
      Shape.box(
        Rect.fromLTWH(x - 1.5, f.g0 - 9, 3, 11),
        radius: 1,
        fill: Fill.solid(night ? p.indigoDeep : p.inkFaint),
      ),
    );
    if ((x - lm).abs() > 26) {
      stakes.add(SceneText('$m m', x: x, y: f.g0 + 22, role: TextRole.note));
    }
  }

  // Captions: what is happening now.
  final vx = (s * math.cos(_rad(a))).round(),
      vy = (s * math.sin(_rad(a))).round();
  final m = r.round();
  final lo = math.min(a, pair), hi = math.max(a, pair);
  final String caption;
  if (grabbing) {
    caption = a == 45
        ? '45° splits the throw evenly, as much across as up. Let go to fire'
        : '$a° pairs with $pair°: the same box turned on its side. Let go to fire both';
  } else if (!flying) {
    caption = i == 0 && !c.learnerSet
        ? 'Drag the gold arrow: tilt it to aim, stretch it to throw harder'
        : '${_tour[i].name}: $a° at $s m/s';
  } else if (!ghost && landedA) {
    caption =
        '45° goes furthest at $s m/s, $m m: across equals up, the biggest box there is';
  } else if (ghost && landedA && landedG) {
    caption =
        '$lo° and $hi° land on the same spot, $m m: across and up just swap places';
  } else if (ghost && (landedA || landedG)) {
    final first = tA <= tG ? a : pair;
    caption =
        '$first° comes down at $m m. Now watch where ${first == lo ? hi : lo}° lands';
  } else {
    caption =
        'The shadow glides at a steady $vx m/s while gravity bends the ball back down';
  }

  final boxW = arm * cs, boxH = arm * sn;
  final lr = arm + 48, gl = arm + 26;
  final limitFlip = lm > w - 150;
  return Stack(
    children: [
      Landscape(
        horizon: f.g0,
        moon: Offset(w * .84, lay.height * .2),
        hills: true,
        trees: const [.27, .31, .56, .6, .63, .88, .95],
        grass: true,
        rim: true,
      ),
      if (night)
        Sketch([
          Shape.oval(
            pivot,
            w * .22,
            lay.height * .07,
            fill: Fill.radial(p.indigo.withValues(alpha: .35)),
          ),
        ]),
      Sketch(shapes),
      ...stakes,
      SceneText(
        'furthest at $s m/s',
        x: lm + (limitFlip ? -10 : 10),
        y: f.g0 + 42,
        anchor: limitFlip ? Alignment.centerRight : Alignment.centerLeft,
        role: TextRole.note,
        color: p.coralInk,
      ),
      if (boxW - rl > 70 && boxH > 72)
        SceneText(
          '$vx × $vy',
          x: f.x0 + boxW * .7,
          y: f.g0 - math.max(boxH * .34, 40),
          role: TextRole.value,
          size: 15,
          color: night ? const Color(0xFFFFE3A0) : p.goldInk,
        ),
      if (boxW - rl > 56 && boxH > 24)
        SceneText(
          'across',
          x: f.x0 + rl + (boxW - rl) / 2,
          y: f.g0 - 7,
          anchor: Alignment.bottomCenter,
          role: TextRole.note,
          color: night ? const Color(0xFFFFF0C8) : p.goldInk,
        ),
      if (boxH > rl + 50)
        SceneText(
          'up',
          x: f.x0 + 14,
          y: f.g0 - rl - (boxH - rl) / 2,
          role: TextRole.note,
          color: night ? const Color(0xFFFFF0C8) : p.goldInk,
          turn: -math.pi / 2,
        ),
      if (ghost)
        SceneText(
          '$pair°',
          x: f.x0 + gl * math.cos(_rad(90 - angle)),
          y: f.g0 - gl * math.sin(_rad(90 - angle)),
          role: TextRole.value,
          size: 17,
          color: p.lilacInk,
        ),
      SceneText(
        '$a°',
        x: f.x0 + lr * cs,
        y: f.g0 - lr * sn - 4,
        role: TextRole.big,
        size: 24,
        color: p.goldInk,
      ),
      SceneText(
        '$s m/s',
        x: f.x0 + lr * cs,
        y: f.g0 - lr * sn + 18,
        role: TextRole.note,
        color: night ? const Color(0xFFFFE3A0) : p.ink,
      ),
      ...flagWidgets,
      SceneText(
        caption,
        x: w / 2,
        y: 22,
        anchor: Alignment.topCenter,
        role: TextRole.caption,
        maxWidth: math.min(w * .86, 900),
        maxLines: 2,
      ),
      Grabbable(
        id: 'aim',
        rule: GrabRule.polar(
          input: 'angle',
          radiusInput: 'speed',
          pivot: pivot,
          unitsPerValue: f.arm / _vMax,
          magnets: const [45],
        ),
        x: tip.dx,
        y: tip.dy,
        hint: 'drag the arrow',
        // Below the arrow, clear of the angle label that rides past its tip.
        hintOffset: Offset(sn * 26, cs * 26),
        hintAnchor: Alignment.topLeft,
        child: const SizedBox.square(dimension: 28),
      ),
    ],
  );
}

/// The chat object: the launcher on its meadow, one gold arc with the ball
/// gliding along it, and the landing flag.
Widget _compact(SceneView v) {
  final p = v.palette, lay = v.layout;
  final night = p.isNight;
  final g0 = lay.height * .74, x0 = lay.left + 20;
  const a = 40.0, s = 20.0;
  final reach = range(a, s);
  final sc = (lay.right - 40 - x0) / reach;
  Offset at(Offset m) => Offset(x0 + m.dx * sc, g0 - math.max(0, m.dy) * sc);
  final t = flightTime(a, s);
  final arc = SketchPath.points([
    for (var k = 0; k <= 48; k++) at(_pos(a, s, t * k / 48)),
  ]);
  final f = v.reducedMotion ? .5 : (v.ambient / 4.5) % 1;
  final ball = arc.at(f);
  final rl = 22.0, pivot = Offset(x0, g0);
  final end = arc.end;
  return Stack(
    children: [
      Landscape(
        horizon: g0,
        moon: Offset(lay.width * .82, lay.height * .2),
        hills: true,
        trees: const [.3, .62, .9],
        grass: true,
        rim: true,
      ),
      Sketch([
        Shape.path(
          arc,
          stroke: p.gold.withValues(alpha: .9),
          strokeWidth: 2.5,
          dash: const [1, 7],
        ),
        Shape.line(
          end,
          end - const Offset(0, 40),
          stroke: night ? const Color(0xFFD9FFF1) : p.mintInk,
          strokeWidth: 2,
        ),
        Shape.polygon(
          [
            end - const Offset(0, 40),
            end + const Offset(26, -40),
            end + const Offset(20, -32),
            end + const Offset(26, -24),
            end - const Offset(0, 24),
          ],
          fill: Fill.solid(p.mint),
          shadow: true,
        ),
        Shape.oval(
          pivot + const Offset(0, 2),
          rl * 1.6,
          rl * .28,
          fill: Fill.solid(p.shade),
        ),
        Shape.box(
          Rect.fromLTWH(x0 - 6, g0 - 8, 40, 16),
          radius: 8,
          fill: Fill.vertical(const Color(0xFFFFFFFF), p.lilac),
          turn: -_rad(a),
          pivot: pivot,
          shadow: true,
        ),
        Shape.path(
          SketchPath.points([
            for (var k = 0; k <= 24; k++)
              pivot +
                  Offset(
                    -rl * math.cos(math.pi * k / 24),
                    -rl * math.sin(math.pi * k / 24),
                  ),
          ]),
          closed: true,
          fill: Fill.vertical(
            p.body,
            night ? const Color(0xFF8F8BD6) : const Color(0xFFB4B0EA),
          ),
          shadow: true,
        ),
        if (night)
          Shape.circle(
            ball,
            18,
            fill: Fill.radial(p.gold.withValues(alpha: .9)),
          ),
        Shape.circle(
          ball,
          7,
          fill: Fill.vertical(p.goldLight, p.goldDeep),
          shadow: true,
        ),
      ]),
    ],
  );
}
