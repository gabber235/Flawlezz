// The lesson moment every concept storyboards: the tutor asks where a 35° and
// a 55° throw land, holds the scene, hears the prediction, plays on, changes
// the scenario and lets the learner look back. The scene is drawn with the
// visual kit's own parts; the stakes are real grabbables.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:visual_kit/visual_kit.dart';

/// The beats of the storyboard, in order.
enum Beat { ask, listen, reveal, adapt, lookBack }

const beatNames = {
  Beat.ask: '1 Asks, and holds the throw',
  Beat.listen: '2 Hears the prediction',
  Beat.reveal: '3 Plays on',
  Beat.adapt: '4 Changes the scenario',
  Beat.lookBack: '5 Looks back',
};

double _rad(num d) => d * math.pi / 180;

/// One state of the throw scene. Plain data, so a frame is a value.
@immutable
class Shot {
  const Shot({
    this.angles = const [35, 55],
    this.speed = 24,
    this.moon = false,
    this.flight = 0,
    this.held = false,
    this.guesses = const {},
    this.placed = false,
    this.gaps = false,
    this.clearTop = 0,
    this.groundAt,
  });

  /// Launch angles in degrees; the first is gold, the second lilac.
  final List<int> angles;
  final double speed;

  /// Moon gravity and a Moon backdrop instead of the meadow.
  final bool moon;

  /// How far the throws are, 0 to 1 of the longest flight.
  final double flight;

  /// The tutor holds the scene here until the learner predicts.
  final bool held;

  /// The learner's stakes: angle to metres. [placed] is false while they
  /// still wait at the side.
  final Map<int, double> guesses;
  final bool placed;

  /// Shows how far each stake was from the landing.
  final bool gaps;

  /// Pixels at the top the screen around the stage writes on.
  final double clearTop;

  /// Where the ground starts, as a fraction of the stage height.
  final double? groundAt;

  double get g => moon ? 1.62 : 9.8;
  double range(num a) => speed * speed * math.sin(2 * _rad(a)) / g;
  double airTime(num a) => 2 * speed * math.sin(_rad(a)) / g;
  double get longest => angles.map(airTime).reduce(math.max);
  bool get landed => flight >= 1;

  Shot clear(double top, {double? groundAt}) => Shot(
    angles: angles,
    speed: speed,
    moon: moon,
    flight: flight,
    held: held,
    guesses: guesses,
    placed: placed,
    gaps: gaps,
    clearTop: top,
    groundAt: groundAt ?? this.groundAt,
  );
}

const _stakes = {55: 40.0, 35: 60.0};

/// The scene at each beat. Looking back shows the earlier 45° throw.
Shot shotFor(Beat beat) => switch (beat) {
  Beat.ask => const Shot(flight: .17, held: true, guesses: {55: 63, 35: 67}),
  Beat.listen => const Shot(
    flight: .17,
    held: true,
    guesses: _stakes,
    placed: true,
  ),
  Beat.reveal => const Shot(
    flight: 1,
    guesses: _stakes,
    placed: true,
    gaps: true,
  ),
  Beat.adapt => const Shot(flight: 1, moon: true),
  Beat.lookBack => history[1].shot,
};

/// What the tutor says at each beat: plain, direct, no praise.
const tutorLine = {
  Beat.ask:
      'Same speed, two throws: 35° and 55°. Where does each one come down?',
  Beat.listen:
      'Same speed, two throws: 35° and 55°. Where does each one come down?',
  Beat.reveal: 'Both land at 55 m.',
  Beat.adapt: 'On the Moon they still land together, at 334 m.',
  Beat.lookBack: 'You said steeper goes further, so we threw at 45°: 59 m.',
};

/// The sentence after it, where the tutor explains.
const tutorMore = {
  Beat.reveal:
      'The steep throw stays up longer but crosses the ground slower. '
      'The two effects cancel.',
  Beat.adapt: 'Gravity is a sixth, so both fly six times as far.',
};

/// What the learner said, in pieces. A piece with a key is one the tutor
/// picked up: the angle whose stake it placed, or 0 for the scenario.
typedef Said = List<(String, int?)>;

const Said saidPrediction = [
  ('The steep one goes higher, so I think it ', null),
  ('lands shorter, maybe 40 metres', 55),
  ('. The 35 ', null),
  ('goes further, say 60', 35),
  ('.', null),
];

const Said saidMoon = [
  ('Is that only on Earth? ', null),
  ('What about the Moon', 0),
  ('?', null),
];

/// What happened so far, oldest first. Nothing here lists what comes next:
/// the tutor has no fixed plan to show.
typedef Past = ({Shot shot, String title, String how, String ago});

const List<Past> history = [
  (
    shot: Shot(angles: [20], flight: 1),
    title: '20° lands at 38 m',
    how: 'You dragged the arrow low',
    ago: '9 min ago',
  ),
  (
    shot: Shot(angles: [45], flight: 1),
    title: '45° lands at 59 m',
    how: 'You said steeper goes further',
    ago: '6 min ago',
  ),
  (
    shot: Shot(angles: [80], flight: 1),
    title: '80° lands at 20 m',
    how: 'You asked about straight up',
    ago: '4 min ago',
  ),
  (
    shot: Shot(flight: 1, guesses: _stakes, placed: true),
    title: '35° and 55° both land at 55 m',
    how: 'You predicted 60 m and 40 m',
    ago: '1 min ago',
  ),
  (
    shot: Shot(flight: 1, moon: true),
    title: 'On the Moon: both at 334 m',
    how: 'You asked about the Moon',
    ago: 'now',
  ),
];

/// Where the throw is drawn: the launcher, the ground line, metres to units.
class Field {
  Field(this.area, this.shot, {this.k = 1, this.labels = true}) {
    ground = area.bottom;
    x0 = area.left + (labels ? 44 : 14) * k;
    final reach = shot.speed * shot.speed / shot.g;
    final steep = shot.angles.any((a) => a > 60);
    sc = math.min(
      (area.right - x0 - 26 * k) / (reach * 1.14),
      (ground - area.top) / (reach * (steep ? .52 : .4)),
    );
    launcher = (3.0 * sc).clamp(13.0 * k, 30.0 * k);
  }

  /// The field of a whole stage, clear of what the screen writes at the top
  /// and lays over the bottom.
  factory Field.stage(StageLayout lay, Shot shot) {
    final k = lay.compact ? 2.0 : 1.0;
    final labels = !lay.compact;
    final ground = shot.groundAt != null
        ? lay.height * shot.groundAt!
        : lay.contentBottom - (labels ? (shot.gaps ? 92 : 58) : 26) * k;
    final top = shot.clearTop / lay.scale + (labels ? 34 : 16) * k;
    return Field(
      Rect.fromLTRB(lay.left, math.min(top, ground - 60), lay.right, ground),
      shot,
      k: k,
      labels: labels,
    );
  }

  final Rect area;
  final Shot shot;

  /// Size of drawn things (strokes, poles) against scene units.
  final double k;

  /// Whether names and numbers are written; off for small stills.
  final bool labels;
  late final double ground, x0, sc, launcher;

  Offset at(double metres, [double up = 0]) =>
      Offset(x0 + metres * sc, ground - math.max(0, up) * sc);

  Offset pos(num a, double t) => at(
    shot.speed * math.cos(_rad(a)) * t,
    shot.speed * math.sin(_rad(a)) * t - shot.g * t * t / 2,
  );

  double stakeHeight(int a) =>
      (shot.guesses.keys.toList().indexOf(a) == 0 ? 46 : 84) * k;

  /// The top of the stake for angle [a] standing at [metres].
  Offset stakeTop(int a, double metres) =>
      at(metres) - Offset(0, stakeHeight(a));

  /// Where the Earth hangs in the Moon's sky.
  Offset get earth => Offset(area.right - 90 * k, area.top + 6 * k);
}

Color _stroke(StagePalette p, int i) => i == 0 ? p.gold : p.lilac;
Color _ink(StagePalette p, int i) =>
    i == 0 ? (p.isNight ? const Color(0xFFFFE3A0) : p.goldInk) : p.lilacInk;

/// The stake and thread colour of the throw at [angle], as text.
Color angleInk(StagePalette p, Shot shot, int angle) =>
    _ink(p, shot.angles.indexOf(angle));

/// The whole scene of [shot]: backdrop and throw. [extras] adds what a
/// concept writes into the scene itself.
Widget momentScene(
  SceneView v,
  Shot shot, {
  List<Widget> Function(SceneView v, Field f)? extras,
}) {
  final f = Field.stage(v.layout, shot);
  return Stack(
    children: [...backdrop(v, f), ...throwParts(v, f), ...?extras?.call(v, f)],
  );
}

/// The meadow, or the Moon with the Earth in its sky.
List<Widget> backdrop(SceneView v, Field f) {
  final lay = v.layout, p = v.palette, night = p.isNight;
  if (!f.shot.moon) {
    return [
      Landscape(
        horizon: f.ground,
        moon: Offset(lay.width * .86, lay.height * .17),
        hills: true,
        trees: lay.compact
            ? const [.3, .62, .9]
            : const [.27, .31, .56, .6, .63, .88, .95],
        grass: true,
        rim: true,
      ),
    ];
  }
  final dust = night ? const Color(0xFF55537A) : const Color(0xFFD3D0E4);
  final deep = night ? const Color(0xFF282648) : const Color(0xFFB4B0CE);
  final pit = night ? const Color(0xFF3B395E) : const Color(0xFFBEBAD6);
  final rnd = math.Random(4);
  return [
    Setting('space', horizon: f.ground),
    Sketch([
      Shape.box(
        Rect.fromLTRB(-4, f.ground, lay.width + 4, lay.height + 4),
        fill: Fill.vertical(dust, deep),
      ),
      Shape.line(
        Offset(0, f.ground),
        Offset(lay.width, f.ground),
        stroke: night ? const Color(0xFF8C89C4) : const Color(0xFFFFFFFF),
        strokeWidth: 2 * f.k,
      ),
      for (var i = 0; i < 9; i++)
        Shape.oval(
          Offset(
            lay.width * (.06 + .11 * i + rnd.nextDouble() * .05),
            f.ground + (lay.height - f.ground) * (.3 + rnd.nextDouble() * .6),
          ),
          (16 + rnd.nextDouble() * 30) * f.k,
          (4 + rnd.nextDouble() * 5) * f.k,
          fill: Fill.solid(pit),
        ),
      // The Earth, small and far.
      Shape.circle(
        f.earth,
        26 * f.k,
        fill: const Fill.vertical(Color(0xFF7CC4FF), Color(0xFF2B66D4)),
        glow: 14,
        shadow: true,
      ),
      Shape.oval(
        f.earth + Offset(-7 * f.k, -5 * f.k),
        11 * f.k,
        7 * f.k,
        fill: Fill.solid(p.mint),
        turn: -.5,
      ),
      Shape.oval(
        f.earth + Offset(9 * f.k, 10 * f.k),
        7 * f.k,
        4 * f.k,
        fill: Fill.solid(p.mint),
        turn: .4,
      ),
    ]),
  ];
}

String _join(List<int> angles) => angles.map((a) => '$a°').join(' and ');

/// The launcher, the flights, the learner's stakes and the landing flags.
List<Widget> throwParts(SceneView v, Field f) {
  final p = v.palette, night = p.isNight, shot = f.shot, k = f.k;
  final shapes = <Shape>[], texts = <Widget>[], grabs = <Widget>[];
  final right = f.area.right;

  // Distance posts along the ground.
  final step = shot.moon
      ? (50 * f.sc < 54 ? 100 : 50)
      : (10 * f.sc < 54 ? 20 : 10);
  for (var m = step; f.at(m.toDouble()).dx < right - 8; m += step) {
    final x = f.at(m.toDouble()).dx;
    shapes.add(
      Shape.box(
        Rect.fromLTWH(x - 1.5 * k, f.ground - 9 * k, 3 * k, 11 * k),
        radius: 1,
        fill: Fill.solid(night ? p.indigoDeep : p.inkFaint),
      ),
    );
    if (f.labels) {
      texts.add(SceneText('$m m', x: x, y: f.ground + 20, role: TextRole.note));
    }
  }

  // The flights, as far as the shot has let them go.
  final t = shot.flight * shot.longest;
  final pivot = f.at(0);
  final ballR = math.max(1.05 * f.sc, 6.5 * k);
  for (final (i, a) in shot.angles.indexed.toList().reversed) {
    final until = math.min(t, shot.airTime(a));
    if (until <= 0) continue;
    final arc = SketchPath.points([
      for (var n = 0; n <= 56; n++) f.pos(a, until * n / 56),
    ]);
    shapes.add(
      Shape.path(arc, stroke: _stroke(p, i), strokeWidth: 3 * k, glow: 7),
    );
    if (t >= shot.airTime(a)) continue;
    final at = arc.end;
    shapes.addAll([
      Shape.oval(
        Offset(at.dx, f.ground + 2),
        ballR * 1.3,
        ballR * .32,
        fill: Fill.solid(p.shade),
      ),
      if (night && i == 0)
        Shape.circle(
          at,
          ballR * 3,
          fill: Fill.radial(p.gold.withValues(alpha: .9)),
        ),
      Shape.circle(
        at,
        ballR,
        fill: i == 0
            ? Fill.vertical(p.goldLight, p.goldDeep)
            : Fill.vertical(
                Color.lerp(p.lilac, const Color(0xFFFFFFFF), .45)!,
                p.lilac,
              ),
        glow: 6,
        shadow: true,
      ),
      Shape.circle(
        at + Offset(-.33 * ballR, -.33 * ballR),
        ballR * .3,
        fill: const Fill.solid(Color(0xB3FFFFFF)),
      ),
    ]);
    if (shot.held && f.labels) {
      // A small hold mark: this ball waits for the learner.
      final c = at + Offset(ballR + 13 * k, -ballR - 9 * k);
      final bar = night ? const Color(0xFFFFFFFF) : p.ink;
      shapes.addAll([
        Shape.circle(
          c,
          10 * k,
          fill: Fill.solid(
            (night ? const Color(0xFF141240) : const Color(0xFFFFFFFF))
                .withValues(alpha: .8),
          ),
        ),
        for (final dx in [-3.2, 3.2])
          Shape.line(
            c + Offset(dx * k, -4 * k),
            c + Offset(dx * k, 4 * k),
            stroke: bar,
            strokeWidth: 2.6 * k,
          ),
      ]);
    }
  }

  // The launcher: a dome with one barrel per throw.
  final rl = f.launcher, bl = rl * 1.8, bw = rl * .7;
  for (final (i, a) in shot.angles.indexed.toList().reversed) {
    shapes.add(
      Shape.box(
        Rect.fromLTWH(pivot.dx - bw * .2, pivot.dy - bw / 2, bl, bw),
        radius: bw / 2,
        fill: Fill.vertical(const Color(0xFFFFFFFF), _stroke(p, i)),
        turn: -_rad(a),
        pivot: pivot,
        shadow: true,
      ),
    );
    if (f.labels) {
      final d = bl + 22;
      texts.add(
        SceneText(
          '$a°',
          x: pivot.dx + d * math.cos(_rad(a)),
          y: pivot.dy - d * math.sin(_rad(a)),
          role: TextRole.value,
          size: 17,
          color: _ink(p, i),
        ),
      );
    }
  }
  shapes.addAll([
    Shape.oval(
      pivot + const Offset(0, 2),
      rl * 1.6,
      rl * .28,
      fill: Fill.solid(p.shade),
    ),
    Shape.path(
      SketchPath.points([
        for (var n = 0; n <= 24; n++)
          pivot +
              Offset(
                -rl * math.cos(math.pi * n / 24),
                -rl * math.sin(math.pi * n / 24),
              ),
      ]),
      closed: true,
      fill: Fill.vertical(
        p.body,
        night ? const Color(0xFF8F8BD6) : const Color(0xFFB4B0EA),
      ),
      shadow: true,
    ),
    Shape.box(
      Rect.fromLTWH(
        pivot.dx - rl * 1.15,
        pivot.dy - rl * .1,
        rl * 2.3,
        rl * .2,
      ),
      radius: rl * .1,
      fill: Fill.solid(p.bodyShade),
    ),
  ]);

  // Landing flags, one per spot.
  final landings = <int, List<int>>{};
  if (shot.landed) {
    for (final a in shot.angles) {
      landings.putIfAbsent(shot.range(a).round(), () => []).add(a);
    }
  }
  final poleH = f.labels
      ? math.min(150.0, (f.ground - f.area.top) * .82)
      : 36 * k;
  for (final MapEntry(key: m, value: angles) in landings.entries) {
    final x = f.at(shot.range(angles.first)).dx, top = f.ground - poleH;
    final flip = x > right - 110, sg = flip ? -1.0 : 1.0;
    shapes.addAll([
      if (night)
        Shape.oval(
          Offset(x, f.ground),
          30 * k,
          7 * k,
          fill: Fill.radial(p.mint.withValues(alpha: .5)),
        ),
      Shape.line(
        Offset(x, f.ground),
        Offset(x, top),
        stroke: night ? const Color(0xFFD9FFF1) : p.mintInk,
        strokeWidth: 2 * k,
      ),
      Shape.polygon(
        [
          Offset(x, top),
          Offset(x + sg * 28 * k, top),
          Offset(x + sg * 21 * k, top + 8 * k),
          Offset(x + sg * 28 * k, top + 16 * k),
          Offset(x, top + 16 * k),
        ],
        fill: Fill.solid(p.mint),
        shadow: true,
      ),
    ]);
    if (f.labels) {
      texts
        ..add(
          SceneText(
            '$m m',
            x: x + sg * 2,
            y: top - 6,
            anchor: flip ? Alignment.bottomRight : Alignment.bottomLeft,
            role: TextRole.value,
            size: 19,
            color: p.mintInk,
          ),
        )
        ..add(
          SceneText(
            _join(angles),
            x: x + sg * 34,
            y: top + 8,
            anchor: flip ? Alignment.centerRight : Alignment.centerLeft,
            role: TextRole.note,
            color: night ? const Color(0xFFBFF5E3) : p.mintInk,
          ),
        );
    }
  }

  // The learner's stakes: hollow and dashed, because they are guesses.
  for (final (n, a) in shot.guesses.keys.indexed) {
    final i = shot.angles.indexOf(a);
    final m = v.input('g$a');
    final x = f.at(m).dx, top = f.stakeTop(a, m).dy;
    final c = _stroke(p, i), o = shot.placed ? 1.0 : .7;
    shapes.addAll([
      Shape.oval(
        Offset(x, f.ground),
        13 * k,
        4 * k,
        stroke: c,
        strokeWidth: 2 * k,
        opacity: o,
      ),
      Shape.line(
        Offset(x, f.ground),
        Offset(x, top),
        stroke: c,
        strokeWidth: 2.4 * k,
        dash: [5 * k, 4 * k],
        opacity: o,
      ),
      Shape.polygon(
        [
          Offset(x, top),
          Offset(x - 24 * k, top),
          Offset(x - 18 * k, top + 7 * k),
          Offset(x - 24 * k, top + 14 * k),
          Offset(x, top + 14 * k),
        ],
        fill: Fill.solid(c.withValues(alpha: .22)),
        stroke: c,
        strokeWidth: 2 * k,
        opacity: o,
      ),
    ]);
    if (!f.labels) continue;
    texts.add(
      SceneText(
        shot.placed ? '$a°? ${m.round()} m' : '$a°?',
        // Beside the pole; on the pennant's side when the edge is near.
        x: x > right - 96 ? x - 30 : x + 9,
        y: top + 7,
        anchor: x > right - 96 ? Alignment.centerRight : Alignment.centerLeft,
        role: TextRole.value,
        size: 15,
        color: _ink(p, i),
        opacity: o,
      ),
    );
    if (shot.gaps && shot.landed) {
      final land = shot.range(a), y = f.ground + (42 + 22 * n) * k;
      final miss = (m - land).round();
      final xl = f.at(land).dx;
      shapes.addAll([
        Shape.line(Offset(x, y), Offset(xl, y), stroke: c, strokeWidth: 2 * k),
        for (final e in [x, xl])
          Shape.line(
            Offset(e, y - 4 * k),
            Offset(e, y + 4 * k),
            stroke: c,
            strokeWidth: 2 * k,
          ),
      ]);
      texts.add(
        SceneText(
          miss < 0 ? '${-miss} m short' : '$miss m long',
          x: miss < 0 ? x - 8 : x + 8,
          y: y,
          anchor: miss < 0 ? Alignment.centerRight : Alignment.centerLeft,
          role: TextRole.note,
          color: _ink(p, i),
        ),
      );
    }
    if (shot.held) {
      grabs.add(
        Grabbable(
          id: 'g$a',
          rule: GrabRule.line(
            input: 'g$a',
            from: Offset(f.at(0).dx, top + 7 * k),
            to: Offset(f.at(70).dx, top + 7 * k),
          ),
          x: x - 10 * k,
          y: top + 7 * k,
          ring: c,
          hint: !shot.placed && n == 0 ? 'drag' : null,
          hintAnchor: Alignment.bottomRight,
          hintOffset: const Offset(8, -26),
          child: const SizedBox.square(dimension: 26),
        ),
      );
    }
  }

  return [Sketch(shapes), ...texts, ...grabs];
}

/// A stage that shows one [Shot], with its own controller and clock. The
/// stakes are inputs, so dragging one moves it.
class MomentStage extends StatefulWidget {
  const MomentStage(
    this.shot, {
    super.key,
    this.reserveBottom = 0,
    this.radius = 24,
    this.compact = false,
    this.extras,
    this.scene,
  });

  final Shot shot;
  final double reserveBottom, radius;
  final bool compact;
  final List<Widget> Function(SceneView v, Field f)? extras;

  /// Replaces the throw scene (the trail's wide shot).
  final SceneBuilder? scene;

  @override
  State<MomentStage> createState() => _MomentStageState();
}

class _MomentStageState extends State<MomentStage> {
  late final SceneController _c = SceneController(
    VisualSpec(
      title: 'Two throws at one speed',
      big: false,
      inputs: [
        for (final MapEntry(key: a, value: m) in widget.shot.guesses.entries)
          InputSpec(
            'g$a',
            min: 0,
            max: 70,
            initial: m,
            step: 1,
            label: 'where the $a degree throw lands, in metres',
          ),
      ],
    ),
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SceneClock(
    controller: _c,
    child: Stage(
      controller: _c,
      compact: widget.compact,
      reserveBottom: widget.reserveBottom,
      radius: widget.radius,
      scene:
          widget.scene ??
          (v) => momentScene(v, widget.shot, extras: widget.extras),
    ),
  );
}
