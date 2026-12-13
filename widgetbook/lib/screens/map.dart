// The map of one subject, here a networking course. It is the tutor's own
// drawing, not a course outline: regions the tutor grouped, places lit by how
// well they hold, a dotted plan that can change, a few connections, and what
// is fading. Findings from the notebook live on their place. A lesson ends
// on the stage with the tutor's last words; the map takes over only after.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:visual_kit/visual_kit.dart';

import '../lesson_concepts/look.dart';
import '../lesson_concepts/moment.dart' show Said;
import '../lesson_concepts/state_blend.dart';
import '../lesson_concepts/state_lesson.dart';
import '../lesson_concepts/state_scene.dart';
import 'parts.dart';

enum MapMoment { lessonEnd, whole, place, fading }

const mapNames = {
  MapMoment.lessonEnd: 'a Lesson ends, the last words',
  MapMoment.whole: 'b The map takes over',
  MapMoment.place: 'c A place opened',
  MapMoment.fading: 'd What is fading',
};

/// How well a place holds.
enum Hold { solid, today, started, fading, next, ahead }

typedef Region = ({
  String name,
  Offset wide,
  Offset tall,
  Size half,
  bool seen,
});
typedef Place = ({
  String name,
  int region,
  Offset at,
  Hold hold,
  String? state,
});

/// The regions, where they lie on a wide and on a tall map (as a share of
/// it), and half their size on a desktop.
const List<Region> regions = [
  (
    name: 'Performance',
    wide: Offset(.11, .22),
    tall: Offset(.28, .09),
    half: Size(150, 84),
    seen: true,
  ),
  (
    name: 'Design principles',
    wide: Offset(.40, .56),
    tall: Offset(.28, .37),
    half: Size(190, 104),
    seen: true,
  ),
  (
    name: 'Congestion control',
    wide: Offset(.62, .22),
    tall: Offset(.72, .20),
    half: Size(180, 92),
    seen: true,
  ),
  (
    name: 'Wireless LANs',
    wide: Offset(.14, .78),
    tall: Offset(.28, .66),
    half: Size(165, 90),
    seen: true,
  ),
  (
    name: 'Datacenters',
    wide: Offset(.86, .60),
    tall: Offset(.72, .53),
    half: Size(140, 84),
    seen: false,
  ),
  (
    name: 'Programmable networks',
    wide: Offset(.68, .86),
    tall: Offset(.28, .90),
    half: Size(140, 76),
    seen: false,
  ),
  (
    name: 'Quality of service',
    wide: Offset(.88, .17),
    tall: Offset(.72, .84),
    half: Size(108, 62),
    seen: false,
  ),
];

const _today = 2, _endToEnd = 4, _bbr = 5, _dctcp = 6, _hidden = 9, _dc = 11;

const List<Place> places = [
  (
    name: 'Delay and throughput',
    region: 0,
    at: Offset(-70, -12),
    hold: Hold.solid,
    state: '3 findings',
  ),
  (
    name: 'Bandwidth delay product',
    region: 0,
    at: Offset(44, 34),
    hold: Hold.solid,
    state: '2 findings',
  ),
  (
    name: 'Hard and soft state',
    region: 1,
    at: Offset(-60, -6),
    hold: Hold.today,
    state: 'today, 7 findings',
  ),
  (
    name: 'Fate sharing',
    region: 1,
    at: Offset(-130, 50),
    hold: Hold.solid,
    state: '2 findings',
  ),
  (
    name: 'End to end',
    region: 1,
    at: Offset(120, 62),
    hold: Hold.fading,
    state: 'fading, 19 days',
  ),
  (
    name: 'BBR',
    region: 2,
    at: Offset(-104, 24),
    hold: Hold.started,
    state: 'started',
  ),
  (
    name: 'DCTCP',
    region: 2,
    at: Offset(-4, -20),
    hold: Hold.next,
    state: 'next',
  ),
  (name: 'HULL', region: 2, at: Offset(88, 28), hold: Hold.ahead, state: null),
  (
    name: 'DCF',
    region: 3,
    at: Offset(-98, -12),
    hold: Hold.solid,
    state: '3 findings',
  ),
  (
    name: 'Hidden terminal',
    region: 3,
    at: Offset(-18, 34),
    hold: Hold.fading,
    state: 'fading, 12 days',
  ),
  (
    name: 'RTS/CTS',
    region: 3,
    at: Offset(72, -18),
    hold: Hold.solid,
    state: '2 findings',
  ),
  (
    name: 'Datacenter networks',
    region: 4,
    at: Offset(-70, -14),
    hold: Hold.ahead,
    state: null,
  ),
  (name: 'RDMA', region: 4, at: Offset(28, 32), hold: Hold.ahead, state: null),
  (name: 'SDN', region: 5, at: Offset(-62, 12), hold: Hold.ahead, state: null),
  (name: 'P4', region: 5, at: Offset(36, -10), hold: Hold.ahead, state: null),
  (
    name: 'QoS and jitter',
    region: 6,
    at: Offset(-58, 2),
    hold: Hold.ahead,
    state: null,
  ),
];

/// Connections the tutor drew between places, some with a word on them.
/// The last number lifts the word off the line, clear of a region's name.
const _links = [
  (1, _bbr, 'BBR paces to this', 0.0),
  (_today, _bbr, 'both forget on a timer', 34.0),
  (7, 15, null, 0.0),
  (12, _dctcp, null, 0.0),
];

/// The plan for now, as a dotted route. It is redrawn when the plan changes.
const _plan = [_today, _dctcp, _dc];

const _says = {
  MapMoment.lessonEnd:
      'Hard state has to be told to forget. Soft state forgets unless it is '
      'reminded, which is why a reboot costs it nothing.',
  MapMoment.whole:
      'Seven findings from today are on the map. Hard and soft state holds '
      'now.',
  MapMoment.place: 'Hard and soft state: 7 findings, 1 question still open.',
  MapMoment.fading:
      'Two places are fading: end to end, 19 days, and the hidden terminal, '
      '12 days.',
};

const _after = {
  MapMoment.lessonEnd:
      'Still open: why 3 missed refreshes, and not 1. I will start there '
      'next time. The map is ready when you are.',
  MapMoment.whole:
      'Plan for now: DCTCP next, then datacenter networks. End to end and '
      'the hidden terminal are fading.',
  MapMoment.place:
      'Pick a finding to put it back on the stage, or go on from here.',
  MapMoment.fading: 'About 4 minutes brings both back. Or go on to DCTCP.',
};

const _prompt = {
  MapMoment.lessonEnd: 'Say anything, or go to the map.',
  MapMoment.whole: 'Say where you want to go, or pick a place.',
  MapMoment.place: 'Pick a finding, or say where to go.',
};

const Said _heard = [('Do ', null), ('the fading ones', 1), (' first.', null)];

/// Where everything on the map is, for one size of it.
class MapGeo {
  MapGeo(this.size, {required this.tall, this.zoom = 1, this.focus}) {
    base = tall
        ? (math.min(size.width / 374, size.height / 600) * .55).clamp(.4, .7)
        : math.min(size.width / 1376, size.height / 600).clamp(.5, 1.0);
  }

  final Size size;
  final bool tall;

  /// How far the map is zoomed in on the place [focus].
  final double zoom;
  final int? focus;
  late final double base;

  double get k => base * zoom;

  /// Whether every place has room for its name.
  bool get detailed => k >= .8;
  double get dot => (11 * k).clamp(6.0, 13.0);

  Offset _flat(Offset share, Offset off) =>
      Offset(share.dx * size.width, share.dy * size.height) + off * base;
  Offset _share(int region) =>
      tall ? regions[region].tall : regions[region].wide;
  Offset _seen(Offset p) {
    final f = focus;
    if (f == null) return p;
    final centre = _flat(_share(places[f].region), places[f].at);
    return size.center(Offset.zero) + (p - centre) * zoom;
  }

  Offset region(int i) => _seen(_flat(_share(i), Offset.zero));
  Size half(int i) => regions[i].half * k;
  Offset place(int i) => _seen(_flat(_share(places[i].region), places[i].at));
}

class MapFrame extends StatelessWidget {
  const MapFrame(this.moment, {super.key});
  final MapMoment moment;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final size = box.biggest;
      return moment == MapMoment.lessonEnd
          ? _end(context, size)
          : _map(context, size);
    },
  );

  /// The last moment of a lesson: the scene stays, and the tutor's last
  /// words stay readable until the learner moves on.
  Widget _end(BuildContext context, Size size) {
    final look = Look.of(context), p = StagePalette.of(context);
    final w = size.width, h = size.height;
    final wide = w > h, desk = w >= 1000;
    final m = desk ? 12.0 : 8.0, inset = desk ? 14.0 : 8.0;
    final stage = Rect.fromLTRB(m, m, w - m, h - m);
    final stripH = VoiceStrip.heightFor(
      wide ? 22 : 44,
      leading: true,
      dense: !desk,
    );
    final strip = Rect.fromLTRB(
      stage.left + inset,
      stage.bottom - inset - stripH,
      stage.right - inset,
      stage.bottom - inset,
    );
    final clear = desk ? 232.0 : (wide ? 106.0 : 250.0);
    final textL = stage.left + (desk ? 28.0 : 14.0);
    final textTop = stage.top + (desk ? 30.0 : 14.0);
    return ColoredBox(
      color: look.paper,
      child: Stack(
        children: [
          Positioned.fromRect(
            rect: stage,
            child: FitStage(
              const Net(NetView.reboot, rows: 3),
              clear: clear,
              reserve: stripH + inset + 8,
              radius: desk ? 28 : 24,
            ),
          ),
          Positioned(
            left: textL,
            top: textTop,
            width: wide
                ? math.min(stage.width * (desk ? .62 : .8), 760)
                : stage.width - 28,
            height: stage.top + clear - textTop - 6,
            child: Says(
              _says[moment]!,
              _after[moment],
              style: display(
                desk ? 29 : (wide ? 19 : 21),
                p.ink,
              ).copyWith(shadows: haloOf(p)),
              next: body(
                desk ? 17 : 14,
                p.ink.withValues(alpha: .9),
              ).copyWith(shadows: haloOf(p)),
              lines: 5,
            ),
          ),
          if (wide)
            Positioned(
              right: w - stage.right + inset,
              top: stage.top + inset,
              child: NotebookTab(
                7,
                width: desk ? 132 : 108,
                height: desk ? 40 : 34,
                open: true,
                glass: true,
              ),
            ),
          Positioned.fromRect(
            rect: strip,
            child: VoiceStrip(
              prompt: _prompt[moment],
              dense: !desk,
              tutor: const [(.3, 1.0)],
              leading: const InkButton(
                'To the map',
                glyph: Glyph.path,
                dense: true,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _map(BuildContext context, Size size) {
    final look = Look.of(context);
    final w = size.width, h = size.height;
    final wide = w > h, desk = w >= 1000;
    final m = desk ? 12.0 : 8.0, inset = desk ? 14.0 : 8.0;
    final opened = moment == MapMoment.place;
    final paneW = opened && wide ? (desk ? 440.0 : 304.0) : 0.0;
    final sheetH = opened && !wide ? h * .5 : 0.0;
    final table = Rect.fromLTRB(m, m, w - paneW - m, h - m);

    final heard = moment == MapMoment.fading
        ? Heard(
            _heard,
            style: VoiceStrip.style(look, dense: !desk),
            picked: (_) => VoiceStrip.style(look, dense: !desk, picked: true),
            maxWidth: VoiceStrip.textWidth(
              table.width - 2 * inset,
              dense: !desk,
            ),
          )
        : null;
    final stripH = VoiceStrip.heightFor(wide ? 22 : 44, dense: !desk);
    final strip = Rect.fromLTRB(
      table.left + inset,
      table.bottom - inset - stripH,
      table.right - inset,
      table.bottom - inset,
    );
    final docked = sheetH > 0;
    final clear = desk ? 150.0 : (wide ? 70.0 : 158.0);
    final area = Rect.fromLTRB(
      table.left,
      table.top + clear,
      table.right,
      docked ? h - sheetH : strip.top - 6,
    );
    final geo = MapGeo(
      area.size,
      tall: !wide,
      zoom: opened ? (desk ? 1.4 : (wide ? 2.0 : 1.6)) : 1,
      focus: opened ? _today : null,
    );
    final lit = switch (moment) {
      MapMoment.fading => const {_endToEnd, _hidden},
      _ => null,
    };
    final textL = table.left + (desk ? 28.0 : 14.0);
    final textTop = table.top + (desk ? 30.0 : 14.0);

    return ColoredBox(
      color: look.paper,
      child: Stack(
        children: [
          Positioned.fromRect(
            rect: table,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: look.sea,
                borderRadius: BorderRadius.circular(desk ? 28 : 24),
              ),
            ),
          ),
          Positioned.fromRect(
            rect: area,
            child: ClipRect(
              child: _Chart(
                geo,
                lit: lit,
                landed: moment == MapMoment.whole,
                desk: desk,
              ),
            ),
          ),
          Positioned(
            left: textL,
            top: textTop,
            width: wide
                ? math.min(table.width * (desk ? .66 : .9), 800)
                : table.width - 28,
            height: table.top + clear - textTop - 4,
            child: Says(
              _says[moment]!,
              desk || !wide ? _after[moment] : null,
              style: display(desk ? 29 : (wide ? 19 : 21), look.ink),
              next: body(desk ? 16 : 14, look.soft),
              lines: wide ? 2 : 4,
            ),
          ),
          if (!docked)
            Positioned.fromRect(
              rect: strip,
              child: VoiceStrip(
                heard: heard,
                prompt: _prompt[moment],
                glass: false,
                dense: !desk,
                tutor: const [(.1, .55)],
                learner: heard == null ? const [] : const [(.62, .95)],
              ),
            ),
          if (heard case final heard?)
            Threads([
              for (final to in [_endToEnd, _hidden])
                (
                  from: strip.topLeft + VoiceStrip.textAt + heard.anchor(1)!,
                  to: area.topLeft + geo.place(to) + Offset(0, geo.dot + 5),
                  color: look.voice,
                ),
            ]),
          if (paneW > 0)
            Positioned(
              left: w - paneW,
              top: 0,
              right: 0,
              bottom: 0,
              child: Padding(
                padding: desk
                    ? const EdgeInsets.fromLTRB(12, 26, 30, 20)
                    : const EdgeInsets.fromLTRB(6, 10, 14, 6),
                child: _PlacePage(desk: desk, dock: false),
              ),
            ),
          if (docked)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: sheetH,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: look.paper,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                  border: Border.all(color: look.line),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x33000000),
                      blurRadius: 24,
                      offset: Offset(0, -6),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                  child: Column(
                    children: [
                      Container(
                        width: 44,
                        height: 5,
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: look.line,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const Expanded(
                        child: _PlacePage(desk: false, dock: true),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The drawing itself with its names.
class _Chart extends StatelessWidget {
  const _Chart(
    this.geo, {
    required this.lit,
    required this.landed,
    required this.desk,
  });
  final MapGeo geo;

  /// The places that matter right now; the rest step back. Null for all.
  final Set<int>? lit;

  /// Whether today's findings have just arrived on their place.
  final bool landed;
  final bool desk;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context), p = StagePalette.of(context);
    final dot = geo.dot;
    bool named(int i) =>
        geo.detailed ||
        (lit?.contains(i) ?? false) ||
        const {Hold.today, Hold.fading, Hold.next}.contains(places[i].hold);
    double see(int i) => lit == null || lit!.contains(i) ? 1 : .45;
    final nameSize = geo.detailed ? 13.0 : 12.0;
    final today = geo.place(_today);
    final cardW = desk ? 286.0 : 224.0;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _MapPainter(
              geo,
              look,
              p,
              lit,
              // Where the card cannot sit beside its place, a line ties
              // the two together.
              leader: landed && !desk && !geo.tall
                  ? (
                      Offset(today.dx - cardW * .05, 58),
                      today - Offset(0, dot + 8),
                    )
                  : null,
            ),
          ),
        ),
        for (final (i, region) in regions.indexed)
          Positioned(
            left: geo.region(i).dx - 110,
            top: geo.region(i).dy - geo.half(i).height + 7 * geo.k,
            width: 220,
            child: Opacity(
              opacity: lit == null ? 1 : .6,
              child: Text(
                region.name,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: display(
                  (15 * geo.k).clamp(11.5, 17.0),
                  look.topicInk(i),
                  w: region.seen ? 700 : 600,
                ).copyWith(shadows: _clear(look)),
              ),
            ),
          ),
        if (geo.detailed)
          for (final (a, b, word, lift) in _links)
            if (word != null)
              Positioned(
                left: (geo.place(a).dx + geo.place(b).dx) / 2 - 80,
                top:
                    (geo.place(a).dy + geo.place(b).dy) / 2 -
                    (30 + lift) * geo.k,
                width: 160,
                child: Center(
                  child: Opacity(
                    opacity: lit == null ? 1 : .5,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: chunk(look, radius: 10, depth: 2),
                      child: Text(word, style: hand(12.5, look.soft, h: 1.2)),
                    ),
                  ),
                ),
              ),
        for (final (i, place) in places.indexed)
          if (named(i))
            Positioned(
              left: geo.place(i).dx + dot + 6,
              top: geo.place(i).dy - nameSize * .7,
              width: geo.detailed ? 104 : 96,
              child: Opacity(
                opacity: see(i),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      place.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: body(
                        nameSize,
                        place.hold == Hold.ahead ? look.soft : look.ink,
                        w: place.hold == Hold.ahead ? 550 : 700,
                        h: 1.18,
                      ).copyWith(shadows: _clear(look)),
                    ),
                    if (place.state case final state?)
                      Text(
                        geo.detailed ? state : state.split(',').first,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: body(
                          11.5,
                          place.hold == Hold.fading ? p.coralInk : look.soft,
                          w: place.hold == Hold.fading ? 700 : 450,
                          h: 1.25,
                        ).copyWith(shadows: _clear(look)),
                      ),
                  ],
                ),
              ),
            ),
        if (landed)
          geo.tall
              ? Positioned(
                  left: 6,
                  top: geo.region(1).dy - geo.half(1).height - 62,
                  width: 178,
                  child: Transform.rotate(
                    angle: -.02,
                    child: const FindingCard.plain(
                      'No storm: the senders are not in step',
                      'You said their clocks differ',
                      desk: false,
                    ),
                  ),
                )
              : Positioned(
                  left: desk
                      ? math.max(6, today.dx - dot - 14 - cardW)
                      : today.dx - cardW * .55,
                  top: desk ? today.dy - 36 : 2,
                  width: cardW,
                  child: Transform.rotate(
                    angle: -.02,
                    child: FindingCard(
                      past[6],
                      asked: null,
                      desk: desk,
                      chosen: false,
                      solid: true,
                      tag: desk ? '+ 6 more' : null,
                    ),
                  ),
                ),
      ],
    );
  }
}

/// A soft edge of the land's own colour around a name, so a line that runs
/// under it never cuts through the letters.
List<Shadow> _clear(Look look) => [
  for (final blur in const [2.0, 4.0, 8.0])
    Shadow(color: look.panel.withValues(alpha: .9), blurRadius: blur),
];

class _MapPainter extends CustomPainter {
  _MapPainter(this.geo, this.look, this.p, this.lit, {this.leader});
  final (Offset, Offset)? leader;
  final MapGeo geo;
  final Look look;
  final StagePalette p;
  final Set<int>? lit;

  static Path _blob(Offset c, Size half, int seed, [double grow = 1]) {
    const n = 12;
    final pts = [
      for (var i = 0; i < n; i++)
        c +
            Offset(
                  math.cos(i / n * math.pi * 2) * half.width,
                  math.sin(i / n * math.pi * 2) * half.height,
                ) *
                (grow *
                    (1 +
                        .07 * math.sin(i * 2.1 + seed * 1.7) +
                        .04 * math.cos(i * 3.3 + seed))),
    ];
    Offset mid(int i) => (pts[i % n] + pts[(i + 1) % n]) / 2;
    final path = Path()..moveTo(mid(n - 1).dx, mid(n - 1).dy);
    for (var i = 0; i < n; i++) {
      path.quadraticBezierTo(pts[i].dx, pts[i].dy, mid(i).dx, mid(i).dy);
    }
    return path..close();
  }

  static void _dashed(
    Canvas canvas,
    Path path,
    Paint paint, {
    double on = 6,
    double off = 5,
  }) {
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += on + off) {
        canvas.drawPath(
          metric.extractPath(d, math.min(d + on, metric.length)),
          paint,
        );
      }
    }
  }

  /// A gently bent line between two places, stopping short of both.
  Path _route(Offset a, Offset b, {double bend = .14, double gap = 0}) {
    final d = b - a, length = d.distance;
    if (length < 1) return Path();
    final u = d / length;
    final from = a + u * gap, to = b - u * gap;
    final c = (from + to) / 2 + Offset(-u.dy, u.dx) * length * bend;
    return Path()
      ..moveTo(from.dx, from.dy)
      ..quadraticBezierTo(c.dx, c.dy, to.dx, to.dy);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final k = geo.k, dot = geo.dot;
    final back = lit == null ? 1.0 : .55;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    // Land: what has been visited is solid ground with contour lines around
    // it, what lies ahead is only an outline.
    for (final (i, region) in regions.indexed) {
      final c = geo.region(i), half = geo.half(i);
      final colour = look.topic(i);
      if (region.seen) {
        for (final grow in [1.36, 1.18]) {
          canvas.drawPath(
            _blob(c, half, i, grow),
            stroke
              ..strokeWidth = 2
              ..color = look.panel.withValues(
                alpha: (look.night ? .1 : .5) * back,
              ),
          );
        }
        canvas
          // The island's edge: its own colour, standing on the sea.
          ..drawPath(
            _blob(c, half, i).shift(Offset(0, 6 * k)),
            Paint()..color = colour.withValues(alpha: back),
          )
          ..drawPath(
            _blob(c, half, i),
            Paint()..color = look.tint(i, .3).withValues(alpha: back),
          )
          ..drawPath(
            _blob(c, half, i),
            stroke
              ..strokeWidth = 2.5
              ..color = colour.withValues(alpha: back),
          );
      } else {
        canvas.drawPath(
          _blob(c, half, i),
          Paint()..color = colour.withValues(alpha: .1 * back),
        );
        _dashed(
          canvas,
          _blob(c, half, i),
          stroke
            ..strokeWidth = 2.2
            ..color = colour.withValues(alpha: .8 * back),
          on: 7,
          off: 6,
        );
      }
    }

    // Connections.
    for (final (a, b, _, _) in _links) {
      canvas.drawPath(
        _route(geo.place(a), geo.place(b), gap: dot + 5),
        stroke
          ..strokeWidth = 1.4
          ..color = look.ink.withValues(alpha: .3 * back),
      );
    }

    // The plan: a dotted route with an arrow at each stop.
    final planInk = look.ink.withValues(alpha: lit == null ? .85 : .3);
    for (var i = 0; i + 1 < _plan.length; i++) {
      final a = geo.place(_plan[i]), b = geo.place(_plan[i + 1]);
      final path = _route(a, b, bend: -.16, gap: dot + 8);
      _dashed(
        canvas,
        path,
        stroke
          ..strokeWidth = (3 * k).clamp(2.2, 3.2)
          ..color = planInk,
        on: .5,
        off: 8,
      );
      for (final metric in path.computeMetrics()) {
        final end = metric.getTangentForOffset(metric.length);
        if (end == null) continue;
        final tip = end.position, u = end.vector / end.vector.distance;
        final n = Offset(-u.dy, u.dx);
        canvas.drawPath(
          Path()
            ..moveTo(tip.dx, tip.dy)
            ..lineTo((tip - u * 9 + n * 5).dx, (tip - u * 9 + n * 5).dy)
            ..lineTo((tip - u * 9 - n * 5).dx, (tip - u * 9 - n * 5).dy)
            ..close(),
          Paint()..color = planInk,
        );
      }
    }

    if (leader case (final from, final to)?) {
      canvas
        ..drawLine(
          from,
          to,
          stroke
            ..strokeWidth = 1.6
            ..color = look.ink.withValues(alpha: .7),
        )
        ..drawCircle(to, 2.5, Paint()..color = look.ink);
    }

    // Places, lit by how well they hold.
    for (final (i, place) in places.indexed) {
      final c = geo.place(i);
      final a = lit == null || lit!.contains(i) ? 1.0 : .4;
      final colour = look.topic(place.region);
      final gold = colour.withValues(alpha: a);
      final ring = Rect.fromCircle(center: c, radius: dot);
      switch (place.hold) {
        case Hold.solid || Hold.today:
          canvas
            ..drawCircle(
              c,
              dot + 6,
              Paint()..color = look.panel.withValues(alpha: .85 * a),
            )
            ..drawCircle(c, dot, Paint()..color = gold);
          if (place.hold == Hold.today) {
            canvas.drawCircle(
              c,
              dot + 6,
              stroke
                ..strokeWidth = 2
                ..color = look.ink.withValues(alpha: a),
            );
          }
        case Hold.started:
          canvas
            ..drawArc(ring, -math.pi / 2, math.pi, true, Paint()..color = gold)
            ..drawCircle(
              c,
              dot,
              stroke
                ..strokeWidth = 2.2
                ..color = colour.withValues(alpha: a),
            );
        case Hold.fading:
          canvas.drawCircle(
            c,
            dot,
            Paint()..color = colour.withValues(alpha: .3 * a),
          );
          _dashed(
            canvas,
            Path()..addOval(ring),
            stroke
              ..strokeWidth = 2.2
              ..color = p.coral.withValues(alpha: a),
            on: 4,
            off: 4,
          );
          if (lit?.contains(i) ?? false) {
            canvas.drawCircle(
              c,
              dot + 7,
              stroke
                ..strokeWidth = 1.5
                ..color = p.coral.withValues(alpha: .5),
            );
          }
        case Hold.next:
          _dashed(
            canvas,
            Path()..addOval(ring),
            stroke
              ..strokeWidth = 2
              ..color = look.ink.withValues(alpha: a),
            on: 4,
            off: 3.5,
          );
          canvas.drawCircle(
            c,
            dot * .3,
            Paint()..color = look.ink.withValues(alpha: a),
          );
        case Hold.ahead:
          canvas.drawCircle(
            c,
            dot * .7,
            stroke
              ..strokeWidth = 1.5
              ..color = look.ink.withValues(alpha: .4 * a),
          );
      }
    }
  }

  @override
  bool shouldRepaint(_MapPainter old) => true;
}

/// A place pulled open, the way the notebook opens in a lesson: its
/// findings, what is still open, and what it connects to.
class _PlacePage extends StatelessWidget {
  const _PlacePage({required this.desk, required this.dock});
  final bool desk, dock;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    Widget label(String text) => Padding(
      padding: EdgeInsets.only(top: desk ? 10 : 6, bottom: desk ? 8 : 5),
      child: Text(text, style: body(desk ? 14 : 12.5, look.faint, w: 650)),
    );
    Widget link(String place, String why) => Padding(
      padding: EdgeInsets.only(bottom: desk ? 6 : 4),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$place  ',
              style: body(desk ? 15.5 : 13.5, look.ink, w: 650),
            ),
            TextSpan(text: why),
          ],
        ),
        style: body(desk ? 15.5 : 13.5, look.soft),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Hard and soft state',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: display(desk ? 21 : 17, look.ink),
              ),
            ),
            const SizedBox(width: 8),
            InkButton('Go on from here', dense: !desk),
          ],
        ),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                label('7 findings, the last one today'),
                for (final i in const [6, 4, 2, 1])
                  FindingCard(
                    past[i],
                    asked: null,
                    desk: desk,
                    chosen: false,
                    tag: desk ? (i == 6 ? 'today' : null) : null,
                  ),
                const SizedBox(height: 4),
                OpenChip('Why 3 missed refreshes, and not 1?', desk: desk),
                label('Connects to'),
                link('BBR', 'both forget on a timer'),
                link('Fate sharing', 'state that dies with its owner'),
              ],
            ),
          ),
        ),
        if (dock) ...[
          const SizedBox(height: 4),
          Row(
            children: [
              const VoiceMark(state: Voice.waiting, size: 40),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  _prompt[MapMoment.place]!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: body(13.5, look.soft, h: 1.25),
                ),
              ),
              const SizedBox(width: 8),
              const RoundGlyph(Glyph.keys, label: 'Type instead', size: 38),
            ],
          ),
        ],
      ],
    );
  }
}
