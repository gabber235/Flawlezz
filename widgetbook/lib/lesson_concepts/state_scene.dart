// The scenes of the "Hard state and soft state" lesson: an abstract topic
// with no landscape to lean on. Senders, a router, the state it keeps, the
// refreshes that keep it alive and the clocks that end it, drawn with the
// visual kit's own parts. The crash marker and the refresh slider are real
// grabbables.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:visual_kit/visual_kit.dart';

/// What the stage shows.
enum NetView {
  /// Only the backdrop: a stage with nothing on it yet.
  blank,

  /// The scene is still being made: only the two terms, set large.
  terms,

  /// One sender crashes; how long does each kind of state stay?
  crash,

  /// 10,000 senders that never crash; what does keeping state cost?
  crowd,

  /// A hard state router reboots: every connection is set up again at once.
  storm,

  /// A soft state router reboots: the senders simply keep refreshing.
  reboot,
}

/// One state of the lesson's scene. Plain data, so a frame is a value.
@immutable
class Net {
  const Net(
    this.view, {
    this.interval = 15,
    this.crashAt = 15,
    this.guess,
    this.result = false,
    this.rows = 1,
    this.bare = false,
    this.clearTop = 0,
  });

  final NetView view;

  /// Seconds between refreshes.
  final double interval;

  /// When the sender crashes, in seconds.
  final double crashAt;

  /// The learner's call: seconds after the crash until soft state is gone.
  final double? guess;

  /// Whether the held scene has played on and shows what happened.
  final bool result;

  /// How many senders the reboot view lines up, each on its own clock.
  final int rows;

  /// Whether the terms view leaves the terms to the screen around it and
  /// only says that the scene is being drawn.
  final bool bare;

  /// Pixels at the top the screen around the stage writes on.
  final double clearTop;

  Net clear(double top) => Net(
    view,
    interval: interval,
    crashAt: crashAt,
    guess: guess,
    result: result,
    rows: rows,
    bare: bare,
    clearTop: top,
  );
}

String _thousands(num n) {
  final s = n.round().toString();
  return [
    for (var i = 0; i < s.length; i++) ...[
      if (i > 0 && (s.length - i) % 3 == 0) ',',
      s[i],
    ],
  ].join();
}

/// Where the things of a [Net] stand on a stage, in scene units. The screen
/// around the stage uses it to run threads to them.
class NetGeo {
  NetGeo(StageLayout lay, this.net, {double? interval, double? crashAt})
    : interval = interval ?? net.interval,
      crashAt = crashAt ?? net.crashAt {
    labels = !lay.compact;
    k = lay.compact ? 2 : 1;
    l = lay.left - (lay.compact ? 16 : 0);
    r = lay.right + (lay.compact ? 16 : 0);
    t = net.clearTop / lay.scale + (labels ? 26 : 18);
    b = lay.contentBottom - (labels ? 24 : 18);
    w = r - l;
    h = b - t;
    final row = t + h * (net.view == NetView.crash ? .15 : .3);
    sender = Offset(l + 52 * k, row);
    router = Offset(r - 64 * k, row);
    final wide = net.view == NetView.crowd;
    sliderFrom = wide
        ? Offset(l + w * .16, t + h * .93)
        : Offset(sender.dx + 74 * k, row + 30 * k);
    sliderTo = wide
        ? Offset(l + w * .84, t + h * .93)
        : Offset(router.dx - 84 * k, row + 30 * k);
    lineFrom = l + (labels ? 62 : 8);
    lineTo = r - 14 * k;
    hardY = t + h * .47;
    softY = t + h * .64;
    axisY = t + h * .81;
    stripY = t + h * .72;
  }

  final Net net;
  final double interval, crashAt;
  late final bool labels;
  late final double k, l, r, t, b, w, h;
  late final Offset sender, router, sliderFrom, sliderTo;
  late final double lineFrom, lineTo, hardY, softY, axisY, stripY;

  /// The seconds the crash view's time line spans.
  static const span = 90.0;
  double at(double seconds) => lineFrom + (lineTo - lineFrom) * seconds / span;

  /// The grip of the refresh slider.
  Offset get knob =>
      Offset.lerp(sliderFrom, sliderTo, ((interval - 5) / 25).clamp(0, 1))!;

  /// The top of the learner's stake on the soft row.
  Offset get stake => Offset(at(crashAt + (net.guess ?? 0)), softY - 34 * k);

  /// Where the hard row runs off, still alive.
  Offset get hardEnd => Offset(lineTo - 30 * k, hardY - 9 * k);

  /// The readout of what hard state costs while nothing changes.
  Offset get hardCost => Offset(l + w * .58, t + h * .58);

  /// The router's timeout clock.
  Offset get clock => router + Offset(0, -62 * k);

  /// The refreshes that kept coming while the router was down.
  Offset get outage => Offset(l + w * .45, stripY - 16 * k);
}

Color _hard(StagePalette p) => p.lilac;
Color _soft(StagePalette p) => p.gold;
Color _softInk(StagePalette p) =>
    p.isNight ? const Color(0xFFFFE3A0) : p.goldInk;

List<Shape> _laptop(
  StagePalette p,
  Offset c,
  double k, {
  bool dead = false,
}) => [
  Shape.oval(c + Offset(0, 30 * k), 46 * k, 6 * k, fill: Fill.solid(p.shade)),
  Shape.box(
    Rect.fromCenter(center: c, width: 66 * k, height: 44 * k),
    radius: 8 * k,
    fill: Fill.vertical(p.body, p.bodyShade),
    shadow: true,
  ),
  Shape.box(
    Rect.fromCenter(center: c, width: 54 * k, height: 32 * k),
    radius: 4 * k,
    fill: Fill.solid(dead ? p.inkFaint.withValues(alpha: .55) : p.screen),
  ),
  Shape.box(
    Rect.fromCenter(
      center: c + Offset(0, 26 * k),
      width: 86 * k,
      height: 8 * k,
    ),
    radius: 4 * k,
    fill: Fill.solid(p.bodyShade),
  ),
];

List<Shape> _router(StagePalette p, Offset c, double k, {Color? lamp}) => [
  Shape.oval(c + Offset(0, 30 * k), 60 * k, 7 * k, fill: Fill.solid(p.shade)),
  for (final dx in [-30.0, 30.0])
    Shape.line(
      c + Offset(dx * k, -20 * k),
      c + Offset(dx * 1.3 * k, -44 * k),
      stroke: p.bodyShade,
      strokeWidth: 4 * k,
    ),
  Shape.box(
    Rect.fromCenter(center: c, width: 108 * k, height: 50 * k),
    radius: 13 * k,
    fill: Fill.vertical(p.body, p.bodyShade),
    shadow: true,
  ),
  for (final dx in [-30.0, -14.0, 2.0])
    Shape.circle(
      c + Offset(dx * k, 0),
      4.5 * k,
      fill: Fill.solid(lamp ?? p.mint),
      glow: 5,
    ),
];

/// The crowd: 10,000 senders stand as a block of small lights.
List<Offset> _crowd(Offset c, double k) => [
  for (var row = 0; row < 7; row++)
    for (var col = 0; col < 5; col++)
      c + Offset((col - 2) * 13.0 * k, (row - 3) * 13.0 * k),
];

/// The whole scene of [net].
Widget netScene(SceneView v, Net net) {
  final g = NetGeo(
    v.layout,
    net,
    interval: v.input('interval'),
    crashAt: v.input('crash'),
  );
  return Stack(
    children: [
      const Studio(),
      ...switch (net.view) {
        NetView.blank => const <Widget>[],
        NetView.terms => _terms(v, g),
        NetView.crash => _crash(v, g),
        NetView.crowd || NetView.storm => _many(v, g),
        NetView.reboot => _reboot(v, g),
      },
    ],
  );
}

/// Before the scene exists: the two terms, which need no drawing.
List<Widget> _terms(SceneView v, NetGeo g) {
  final p = v.palette;
  final stacked = g.w < 620 || !g.labels;
  final dots = 1 + (v.ambient * 2).floor() % 3;
  Widget term(
    String name,
    String what,
    Color ink,
    double x,
    double y,
    double wide,
  ) {
    return Stack(
      children: [
        SceneText(
          name,
          x: x,
          y: y,
          anchor: Alignment.topLeft,
          role: TextRole.big,
          size: g.labels ? 30 : 44,
          color: ink,
        ),
        if (g.labels)
          SceneText(
            what,
            x: x,
            y: y + 44,
            anchor: Alignment.topLeft,
            role: TextRole.caption,
            size: 18,
            maxWidth: wide,
            maxLines: 4,
          ),
      ],
    );
  }

  final wide = stacked ? g.w : g.w * .42;
  final y0 = g.t + (g.labels ? g.h * .12 : g.h * .22);
  return [
    if (!g.net.bare) ...[
      Positioned.fill(
        child: term(
          'Hard state',
          'Created and removed only by explicit messages.',
          p.lilacInk,
          g.l,
          y0,
          wide,
        ),
      ),
      Positioned.fill(
        child: term(
          'Soft state',
          'Kept only while refreshes keep arriving. A DNS cache entry, a DHCP '
              'lease.',
          _softInk(p),
          stacked ? g.l : g.l + g.w * .52,
          stacked ? y0 + g.h * .36 : y0,
          wide,
        ),
      ),
    ],
    if (g.labels) ...[
      Sketch([
        Shape.box(
          Rect.fromLTWH(g.l, g.b - 8, g.w, 5),
          radius: 2.5,
          fill: Fill.solid(p.ink.withValues(alpha: .14)),
        ),
        Shape.box(
          Rect.fromLTWH(g.l, g.b - 8, g.w * .22, 5),
          radius: 2.5,
          fill: Fill.solid(p.gold),
          glow: 4,
        ),
      ]),
      SceneText(
        'Drawing the scene: a sender crashes${'.' * dots}',
        x: g.l,
        y: g.b - 18,
        anchor: Alignment.bottomLeft,
      ),
    ],
  ];
}

/// One sender, one router, and a time line with a row for each kind of state.
List<Widget> _crash(SceneView v, NetGeo g) {
  final p = v.palette, k = g.k, net = g.net;
  final crash = g.crashAt, gone = crash + 3 * g.interval;
  final xc = g.at(crash);
  final shapes = <Shape>[], texts = <Widget>[];
  final ink = p.isNight ? const Color(0xFFFFFFFF) : p.ink;

  // The link, with the last refresh on its way.
  shapes.addAll([
    Shape.line(
      g.sender + Offset(46 * k, 0),
      g.router + Offset(-58 * k, 0),
      stroke: p.lilac.withValues(alpha: .6),
      strokeWidth: 2 * k,
      dash: [6 * k, 5 * k],
    ),
    ..._laptop(p, g.sender, k, dead: true),
    ..._router(p, g.router, k),
    // The state the router holds for this sender.
    Shape.box(
      Rect.fromCenter(
        center: g.router + Offset(22 * k, -1 * k),
        width: 36 * k,
        height: 24 * k,
      ),
      radius: 5 * k,
      fill: Fill.vertical(p.goldLight, p.goldDeep),
      glow: 6,
    ),
  ]);

  // The rows: hard stays, soft is the question.
  final bandH = 14 * k;
  Rect band(double y, double from, double to) =>
      Rect.fromLTRB(from, y - bandH / 2, to, y + bandH / 2);
  shapes.addAll([
    Shape.box(
      band(g.hardY, g.at(0), g.lineTo),
      radius: bandH / 2,
      fill: Fill.solid(_hard(p)),
    ),
    Shape.polygon([
      Offset(g.lineTo + 12 * k, g.hardY),
      Offset(g.lineTo - 2 * k, g.hardY - 11 * k),
      Offset(g.lineTo - 2 * k, g.hardY + 11 * k),
    ], fill: Fill.solid(_hard(p))),
    Shape.box(
      band(g.softY, g.at(0), xc),
      radius: bandH / 2,
      fill: Fill.solid(_soft(p)),
      glow: 5,
    ),
    if (net.result)
      Shape.box(
        band(g.softY, xc, g.at(gone)),
        radius: bandH / 2,
        fill: Fill.horizontal(_soft(p), _soft(p).withValues(alpha: .25)),
      )
    else
      Shape.box(
        band(g.softY, xc, g.lineTo),
        radius: bandH / 2,
        stroke: _soft(p),
        strokeWidth: 2 * k,
        dash: [5 * k, 5 * k],
      ),
    // The axis and the refreshes on it: arrived, then missed.
    Shape.line(
      Offset(g.at(0), g.axisY),
      Offset(g.lineTo, g.axisY),
      stroke: ink.withValues(alpha: .35),
      strokeWidth: 1.6 * k,
    ),
  ]);
  for (var s = 0.0; s <= NetGeo.span; s += g.interval) {
    final at = Offset(g.at(s), g.axisY);
    final missed = s > crash && s <= gone;
    if (s <= crash) {
      shapes.add(Shape.circle(at, 6 * k, fill: Fill.solid(_soft(p)), glow: 5));
    } else if (missed) {
      shapes.add(
        Shape.circle(
          at,
          6 * k,
          stroke: _soft(p),
          strokeWidth: 2 * k,
          dash: [3 * k, 3 * k],
        ),
      );
    }
    if (g.labels && (g.w > 600 || (s / g.interval).round().isEven)) {
      texts.add(
        SceneText(
          '${s.round()} s',
          x: at.dx,
          y: g.axisY + 20,
          role: TextRole.note,
        ),
      );
    }
  }

  // The crash, across both rows.
  shapes.addAll([
    Shape.line(
      Offset(xc, g.hardY - 30 * k),
      Offset(xc, g.axisY + 4 * k),
      stroke: p.coral,
      strokeWidth: 2.4 * k,
      dash: [5 * k, 4 * k],
    ),
    for (final s in [-1.0, 1.0])
      Shape.line(
        Offset(xc - 7 * k, g.hardY - 37 * k - 7 * k * s),
        Offset(xc + 7 * k, g.hardY - 37 * k + 7 * k * s),
        stroke: p.coral,
        strokeWidth: 3.4 * k,
      ),
  ]);

  // What happened, or the learner's call while the scene is held.
  if (net.result) {
    final x = g.at(gone);
    shapes.addAll([
      Shape.line(
        Offset(x, g.softY + 8 * k),
        Offset(x, g.softY - 34 * k),
        stroke: p.isNight ? const Color(0xFFD9FFF1) : p.mintInk,
        strokeWidth: 2 * k,
      ),
      Shape.polygon(
        [
          Offset(x, g.softY - 34 * k),
          Offset(x + 24 * k, g.softY - 34 * k),
          Offset(x + 18 * k, g.softY - 27 * k),
          Offset(x + 24 * k, g.softY - 20 * k),
          Offset(x, g.softY - 20 * k),
        ],
        fill: Fill.solid(p.mint),
        shadow: true,
      ),
    ]);
    if (g.labels) {
      texts.add(
        SceneText(
          g.w < 520
              ? 'gone after ${(gone - crash).round()} s'
              : 'gone ${(gone - crash).round()} s after the crash',
          x: x + 30,
          y: g.softY - 27,
          anchor: Alignment.centerLeft,
          role: TextRole.value,
          color: p.mintInk,
        ),
      );
    }
  }
  if (net.guess case final guess?) {
    final x = g.at(crash + guess), top = g.stake.dy;
    shapes.addAll([
      Shape.line(
        Offset(x, g.softY + 8 * k),
        Offset(x, top),
        stroke: _soft(p),
        strokeWidth: 2.4 * k,
        dash: [5 * k, 4 * k],
      ),
      Shape.polygon(
        [
          Offset(x, top),
          Offset(x - 24 * k, top),
          Offset(x - 18 * k, top + 7 * k),
          Offset(x - 24 * k, top + 14 * k),
          Offset(x, top + 14 * k),
        ],
        fill: Fill.solid(_soft(p).withValues(alpha: .22)),
        stroke: _soft(p),
        strokeWidth: 2 * k,
      ),
    ]);
    if (g.labels && !net.result) {
      texts.add(
        SceneText(
          'gone after ${guess.round()} s?',
          x: x - 30,
          y: top + 7,
          anchor: Alignment.centerRight,
          role: TextRole.value,
          size: 15,
          color: _softInk(p),
        ),
      );
    }
  }

  if (g.labels) {
    texts.addAll([
      SceneText(
        'hard',
        x: g.lineFrom - 12,
        y: g.hardY,
        anchor: Alignment.centerRight,
        role: TextRole.value,
        color: p.lilacInk,
      ),
      SceneText(
        'soft',
        x: g.lineFrom - 12,
        y: g.softY,
        anchor: Alignment.centerRight,
        role: TextRole.value,
        color: _softInk(p),
      ),
      SceneText(
        'stays until a message removes it',
        x: g.lineTo - 4,
        y: g.hardY - 14,
        anchor: Alignment.bottomRight,
        role: TextRole.note,
        color: p.lilacInk,
      ),
      SceneText(
        'crash',
        x: xc + 14,
        y: g.hardY - 37,
        anchor: Alignment.centerLeft,
        role: TextRole.value,
        size: 15,
        color: p.coralInk,
      ),
      SceneText(
        'sender',
        x: g.sender.dx,
        y: g.sender.dy - 36,
        role: TextRole.note,
      ),
      SceneText(
        'router',
        x: g.router.dx,
        y: g.router.dy + 44,
        role: TextRole.note,
      ),
      Grabbable(
        id: 'crash',
        rule: GrabRule.line(
          input: 'crash',
          from: Offset(g.at(0), g.hardY - 37),
          to: Offset(g.at(45), g.hardY - 37),
        ),
        x: xc,
        y: g.hardY - 37,
        ring: p.coral,
        hint: net.result ? null : 'drag',
        hintAnchor: Alignment.centerRight,
        hintOffset: const Offset(-24, 0),
        child: const SizedBox.square(dimension: 26),
      ),
      ..._slider(v, g, hint: false),
    ]);
  }
  return [Sketch(shapes), ...texts];
}

/// The refresh interval, on the link it belongs to.
List<Widget> _slider(SceneView v, NetGeo g, {required bool hint}) {
  final p = v.palette, k = g.k;
  return [
    Sketch([
      Shape.line(
        g.sliderFrom,
        g.sliderTo,
        stroke: p.ink.withValues(alpha: .22),
        strokeWidth: 6 * k,
      ),
      Shape.line(g.sliderFrom, g.knob, stroke: p.gold, strokeWidth: 6 * k),
      Shape.circle(
        g.knob,
        11 * k,
        fill: Fill.vertical(p.goldLight, p.goldDeep),
        glow: 6,
        shadow: true,
      ),
    ]),
    SceneText(
      'refresh every ${g.interval.round()} s',
      x: (g.sliderFrom.dx + g.sliderTo.dx) / 2,
      y: g.sliderFrom.dy - 26,
      role: TextRole.value,
      size: 15,
    ),
    Grabbable(
      id: 'interval',
      rule: GrabRule.line(
        input: 'interval',
        from: g.sliderFrom,
        to: g.sliderTo,
      ),
      x: g.knob.dx,
      y: g.knob.dy,
      ringRadius: 18,
      hint: hint ? 'drag' : null,
      hintAnchor: Alignment.centerLeft,
      hintOffset: const Offset(26, 0),
      child: const SizedBox.square(dimension: 26),
    ),
  ];
}

/// 10,000 senders and one router: the steady cost of soft state, or the
/// storm when a hard state router has to learn everything again.
List<Widget> _many(SceneView v, NetGeo g) {
  final p = v.palette, k = g.k;
  final storm = g.net.view == NetView.storm;
  final crowd = _crowd(g.sender + Offset(6 * k, 0), k);
  final into = g.router + Offset(-58 * k, 0);
  final line = storm ? p.coral : p.lilac.withValues(alpha: .55);
  final shapes = <Shape>[];
  final perLine = storm ? 1 : (60 / g.interval / 2).round().clamp(1, 6);
  for (var n = 0; n < 7; n++) {
    final from = crowd[n * 5 + 4] + Offset(8 * k, 0);
    final path = SketchPath.cubic(
      from,
      from + Offset((into.dx - from.dx) * .5, 0),
      into - Offset((into.dx - from.dx) * .35, 0),
      into,
    );
    shapes.add(
      Shape.path(path, stroke: line, strokeWidth: (storm ? 3 : 1.5) * k),
    );
    for (var i = 0; i < perLine; i++) {
      final f = storm ? .86 : ((i + v.ambient * .22 + n * .37) / perLine) % 1.0;
      shapes.add(
        Shape.circle(
          path.at(f),
          (storm ? 6 : 4) * k,
          fill: Fill.solid(storm ? p.coral : p.gold),
          glow: 5,
        ),
      );
    }
  }
  shapes.addAll([
    for (final (i, c) in crowd.indexed)
      Shape.circle(
        c,
        4.2 * k,
        fill: Fill.solid(i % 4 == 0 ? p.body : p.bodyShade),
      ),
    if (storm)
      Shape.circle(
        g.router,
        70 * k,
        fill: Fill.radial(p.coral.withValues(alpha: .55)),
      ),
    // The entries the router keeps, as a stack.
    for (final d in [14.0, 7.0])
      Shape.box(
        Rect.fromCenter(
          center: g.router + Offset(d * k, -d * k),
          width: 108 * k,
          height: 50 * k,
        ),
        radius: 13 * k,
        fill: Fill.solid(p.bodyShade),
        opacity: .6,
      ),
    ..._router(p, g.router, k, lamp: storm ? p.coral : null),
  ]);
  if (storm) {
    // Its queue, full.
    final q = Rect.fromCenter(
      center: g.router + Offset(0, 62 * k),
      width: 120 * k,
      height: 14 * k,
    );
    shapes.addAll([
      Shape.box(q, radius: 7 * k, fill: Fill.solid(p.coral), glow: 6),
    ]);
  }
  if (!g.labels) return [Sketch(shapes)];

  final perMinute = 10000 * 60 / g.interval;
  final mid = g.t + g.h * .58;
  // On a narrow stage the headline would sit on the router's own note.
  final low = storm && g.w < 520
      ? math.max(0.0, g.router.dy + 118 - (mid + 30))
      : 0.0;
  return [
    Sketch(shapes),
    SceneText(
      '10,000 senders',
      x: g.sender.dx + 6,
      y: g.sender.dy + 58,
      role: TextRole.note,
    ),
    SceneText(
      storm ? 'rebooted: knows nothing' : '10,000 entries',
      x: g.router.dx,
      y: g.router.dy + (storm ? 84 : 46),
      role: TextRole.note,
    ),
    if (storm) ...[
      SceneText(
        '10,000 setups at once',
        x: g.l + g.w / 2,
        y: mid + 30 + low,
        role: TextRole.big,
        size: 28,
        color: p.coralInk,
      ),
      SceneText(
        'queues fill, packets drop, round trips grow for everyone',
        x: g.l + g.w / 2,
        y: mid + 62 + low,
        maxWidth: g.w,
        maxLines: 2,
      ),
    ] else ...[
      SceneText(
        _thousands(perMinute),
        x: g.l + g.w * .06,
        y: mid,
        anchor: Alignment.centerLeft,
        role: TextRole.big,
        size: 34,
        color: _softInk(p),
      ),
      SceneText(
        'messages a minute with soft state',
        x: g.l + g.w * .06,
        y: mid + 24,
        anchor: Alignment.topLeft,
        maxWidth: g.w * .4,
        maxLines: 2,
      ),
      SceneText(
        '0',
        x: g.hardCost.dx,
        y: mid,
        anchor: Alignment.centerLeft,
        role: TextRole.big,
        size: 34,
        color: p.lilacInk,
      ),
      SceneText(
        'with hard state, while nothing changes',
        x: g.hardCost.dx,
        y: mid + 24,
        anchor: Alignment.topLeft,
        maxWidth: g.w * .4,
        maxLines: 2,
      ),
      SceneText(
        'state gone ${(3 * g.interval).round()} s after a crash',
        x: (g.sliderFrom.dx + g.sliderTo.dx) / 2,
        y: g.sliderFrom.dy - 44,
        role: TextRole.note,
      ),
      ..._slider(v, g, hint: true),
    ],
  ];
}

/// A soft state router comes back after 5 minutes. Its timeout clock ran
/// here; the senders never noticed and never stopped.
List<Widget> _reboot(SceneView v, NetGeo g) {
  final p = v.palette, k = g.k;
  final crowd = _crowd(g.sender + Offset(6 * k, 0), k);
  final into = g.router + Offset(-58 * k, 0);
  final shapes = <Shape>[];
  for (var n = 0; n < 7; n++) {
    final from = crowd[n * 5 + 4] + Offset(8 * k, 0);
    final path = SketchPath.cubic(
      from,
      from + Offset((into.dx - from.dx) * .5, 0),
      into - Offset((into.dx - from.dx) * .35, 0),
      into,
    );
    shapes.addAll([
      Shape.path(
        path,
        stroke: p.lilac.withValues(alpha: .55),
        strokeWidth: 1.5 * k,
      ),
      Shape.circle(
        path.at((v.ambient * .2 + n * .31) % 1.0),
        4 * k,
        fill: Fill.solid(p.gold),
        glow: 5,
      ),
    ]);
  }
  final ink = p.isNight ? const Color(0xFFFFFFFF) : p.ink;
  final ring = [
    for (var i = 0; i <= 40; i++)
      g.clock +
          Offset(
            22 * k * math.sin(2 * math.pi * .7 * i / 40),
            -22 * k * math.cos(2 * math.pi * .7 * i / 40),
          ),
  ];
  shapes.addAll([
    for (final (i, c) in crowd.indexed)
      Shape.circle(
        c,
        4.2 * k,
        fill: Fill.solid(i % 4 == 0 ? p.body : p.bodyShade),
      ),
    ..._router(p, g.router, k),
    // The timeout clock, on the router.
    Shape.circle(
      g.clock,
      22 * k,
      stroke: ink.withValues(alpha: .25),
      strokeWidth: 5 * k,
    ),
    Shape.path(
      SketchPath.points(ring),
      stroke: p.coral,
      strokeWidth: 5 * k,
      glow: 5,
    ),
    Shape.line(
      g.clock,
      g.clock + Offset(0, -13 * k),
      stroke: ink,
      strokeWidth: 2.4 * k,
    ),
  ]);

  // The senders' refreshes through the outage, one row per sender shown.
  final from = g.l + 6 * k, to = g.r - 6 * k;
  final down = Rect.fromLTRB(
    from + (to - from) * .1,
    g.stripY - 4 * k,
    from + (to - from) * .74,
    g.stripY + (g.net.rows - 1) * 22 * k + 4 * k,
  );
  shapes.add(
    Shape.box(
      down.inflate(12 * k),
      radius: 10 * k,
      fill: Fill.solid(ink.withValues(alpha: .1)),
    ),
  );
  final step = (to - from) / 26;
  for (var row = 0; row < g.net.rows; row++) {
    final y = g.stripY + row * 22 * k;
    final shift = [0.0, .45, .75][row % 3] * step;
    var first = true;
    for (var x = from + shift + step / 2; x < to; x += step) {
      final after = x > down.right + 12 * k;
      final lost = x > down.left - 12 * k && !after;
      shapes.add(
        Shape.circle(
          Offset(x, y),
          (after && first ? 7 : 4.5) * k,
          fill: Fill.solid(
            after ? p.mint : p.gold.withValues(alpha: lost ? .45 : 1),
          ),
          glow: after && first ? 8 : 0,
        ),
      );
      if (after) first = false;
    }
  }
  if (!g.labels) return [Sketch(shapes)];
  return [
    Sketch(shapes),
    SceneText(
      '10,000 senders',
      x: g.sender.dx + 6,
      y: g.sender.dy + 58,
      role: TextRole.note,
    ),
    SceneText(
      'timeout: 45 s',
      x: g.clock.dx - 32,
      y: g.clock.dy,
      anchor: Alignment.centerRight,
      role: TextRole.value,
      size: 15,
      color: p.coralInk,
    ),
    SceneText(
      'router',
      x: g.router.dx,
      y: g.router.dy + 44,
      role: TextRole.note,
    ),
    SceneText(
      g.net.rows > 1
          ? 'three senders, each on its own clock'
          : 'one sender: a refresh every 15 s, also while the router is down',
      x: from,
      y: g.stripY - 30,
      anchor: Alignment.bottomLeft,
      maxWidth: g.w,
      maxLines: 2,
    ),
    SceneText(
      'router down, 5 min',
      x: g.w < 520 ? down.left : down.center.dx,
      y: down.bottom + 24,
      anchor: g.w < 520 ? Alignment.centerLeft : Alignment.center,
      role: TextRole.note,
    ),
    SceneText(
      g.net.rows > 1 ? 'state back, spread over 15 s' : 'state is back',
      x: to,
      y: down.bottom + 24,
      anchor: Alignment.centerRight,
      role: TextRole.value,
      size: 15,
      color: p.mintInk,
    ),
  ];
}

/// A stage that shows one [Net], with its own controller and clock. The
/// crash marker and the refresh slider are inputs, so dragging moves them.
class NetStage extends StatefulWidget {
  const NetStage(
    this.net, {
    super.key,
    this.reserveBottom = 0,
    this.radius = 24,
    this.compact = false,
  });

  final Net net;
  final double reserveBottom, radius;
  final bool compact;

  @override
  State<NetStage> createState() => _NetStageState();
}

class _NetStageState extends State<NetStage> {
  late final SceneController _c = SceneController(
    VisualSpec(
      title: 'Hard state and soft state',
      big: false,
      inputs: [
        InputSpec(
          'crash',
          min: 0,
          max: 45,
          initial: widget.net.crashAt,
          step: 1,
          label: 'when the sender crashes, in seconds',
        ),
        InputSpec(
          'interval',
          min: 5,
          max: 30,
          initial: widget.net.interval,
          step: 5,
          label: 'seconds between refreshes',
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
      scene: (v) => netScene(v, widget.net),
    ),
  );
}

/// A small still of an earlier state of the scene.
class NetStill extends StatelessWidget {
  const NetStill(this.net, {super.key, required this.width, this.radius = 10});
  final Net net;
  final double width, radius;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: width * .62,
    child: IgnorePointer(child: NetStage(net, compact: true, radius: radius)),
  );
}
