import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import '../../study.dart';
import 'art.dart';
import 'plane.dart';
import 'surface.dart';
import 'take.dart';

/// The desk seen from further back. Every version has a fixed place on one
/// plane, and a camera travels between the version being edited and the whole.
///
/// While editing, only [child] is mounted. Its drawing must use
/// `cameras[index]` within [area], in this widget's own coordinates, so that
/// the plane can take over on the same pixels.
class DeskOverview extends StatefulWidget {
  const DeskOverview({
    super.key,
    required this.takes,
    required this.labels,
    required this.index,
    required this.cameras,
    required this.area,
    required this.overview,
    required this.open,
    required this.child,
    required this.path,
  }) : assert(takes.length == labels.length),
       assert(takes.length == cameras.length);

  final List<NetworkTake> takes;
  final List<String> labels;
  final int index;
  final List<DeskCamera> cameras;
  final Rect area;
  final bool overview;

  /// Called at once when a version is chosen. The owner then sets [index] and
  /// clears [overview], which starts the move towards it.
  final ValueChanged<int> open;
  final Widget child;

  /// The route [child] currently lights. Empty when it lights none.
  final List<String> path;

  @override
  State<DeskOverview> createState() => _DeskOverviewState();
}

/// Everything that changes during a move. [presence] hides a neighbour that
/// the editor's framing would otherwise reveal. [glow] lights its route.
typedef _Pose = ({
  Placement camera,
  double out,
  List<double> presence,
  List<double> glow,
});

typedef _Version = ({NetworkView view, List<String> route, Rect bounds});

class _DeskOverviewState extends State<DeskOverview>
    with SingleTickerProviderStateMixin {
  late final flight =
      AnimationController(
        vsync: this,
        value: 1,
        duration: const Duration(milliseconds: 780),
      )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) setState(() {});
      });
  static const ease = Cubic(.45, 0, .12, 1);

  Size viewport = Size.zero;
  double caption = 0;
  List<_Version> versions = const [];

  /// Kept for a whole visit, so an edit during the move cannot shift it.
  DeskPlane? plane;
  _Pose? from;
  ScrollController scroll = ScrollController();

  bool get flying => !flight.isCompleted;

  @override
  void dispose() {
    flight.dispose();
    scroll.dispose();
    super.dispose();
  }

  void survey() => versions = [
    for (final take in widget.takes)
      () {
        final view = NetworkView(
          take,
          noteScale: MediaQuery.textScalerOf(context).scale(17) / 17,
        );
        return (view: view, route: take.route, bounds: view.bounds);
      }(),
  ];

  void arrange() => plane = DeskPlane.arrange(viewport, [
    for (final v in versions) v.bounds,
  ], caption);

  /// Frames the version being left in the middle, as far as the plane allows.
  // Keep the marker on the version we came from until the captions fade.
  // Moving it at the start of a flight would make the first frame jump.
  late int originIndex;
  void enter() {
    originIndex = widget.index;
    survey();
    arrange();
    scroll.dispose();
    scroll = ScrollController(
      initialScrollOffset: plane!.scrollTo(widget.index),
      keepScrollOffset: false,
    );
  }

  double get scrolled => scroll.hasClients && scroll.position.hasPixels
      ? scroll.offset
      : scroll.initialScrollOffset;

  Placement editor(DeskOverview w) {
    final camera = w.cameras[w.index];
    return (offset: w.area.center + camera.pan, scale: camera.scaleIn(w.area));
  }

  _Pose goal(DeskOverview w) {
    final n = versions.length;
    if (w.overview) {
      return (
        camera: (offset: Offset(0, -scrolled), scale: 1),
        out: 1,
        presence: List.filled(n, 1),
        glow: List.filled(n, 1),
      );
    }
    final camera = plane!.closeUp(w.index, editor(w));
    bool inFrame(int i) => camera
        .after(plane!.homes[i])
        .rect(versions[i].bounds)
        .overlaps(Offset.zero & viewport);
    return (
      camera: camera,
      out: 0,
      presence: [
        for (var i = 0; i < n; i++) i != w.index && inFrame(i) ? 0 : 1,
      ],
      glow: [
        for (var i = 0; i < n; i++) i == w.index && w.path.isEmpty ? 0 : 1,
      ],
    );
  }

  _Pose pose(DeskOverview w) {
    final to = goal(w), a = from;
    if (!flying || a == null) return to;
    final t = ease.transform(flight.value);
    // Neighbours only fade near the editor, where the framing is too tight.
    final near = (w.overview ? t / .4 : (t - .6) / .4).clamp(0.0, 1.0);
    List<double> mix(List<double> a, List<double> b, double t) => [
      for (var i = 0; i < b.length; i++) lerpDouble(a[i], b[i], t)!,
    ];
    return (
      camera: glide(a.camera, to.camera, t),
      out: lerpDouble(a.out, to.out, t)!,
      presence: mix(a.presence, to.presence, near),
      glow: mix(a.glow, to.glow, t),
    );
  }

  @override
  void didUpdateWidget(DeskOverview old) {
    super.didUpdateWidget(old);
    final turned = old.overview != widget.overview;
    if (!turned && !(flying && old.index != widget.index)) return;
    if (viewport.isEmpty) return;
    if (plane == null) enter();
    final sameWork =
        old.takes.length == versions.length &&
        widget.takes.length == versions.length;
    if (MediaQuery.disableAnimationsOf(context) || !sameWork) {
      from = null;
      flight.value = 1;
      return;
    }
    from = pose(old);
    flight.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final text = MediaQuery.textScalerOf(context);
    final room = (text.scale(20) * 1.25 + text.scale(16) * 1.4 + 30)
        .ceilToDouble();
    return LayoutBuilder(
      builder: (context, box) {
        final moved = viewport != box.biggest || caption != room;
        viewport = box.biggest;
        caption = room;
        if (!widget.overview && !flying) {
          plane = null;
          return widget.child;
        }
        if (plane == null) {
          enter();
        } else {
          survey();
          if (moved || plane!.homes.length != versions.length) {
            arrange();
            from = null;
          }
        }
        return _desk(context, text);
      },
    );
  }

  Widget _desk(BuildContext context, TextScaler text) {
    final plane = this.plane!;
    final ticks = Listenable.merge([flight, scroll]);
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: CustomPaint(
              painter: _PlaneArt(
                plane,
                versions,
                widget.index,
                editor(widget).scale,
                () => pose(widget),
                text.scale(1),
                ticks,
              ),
            ),
          ),
          IgnorePointer(
            ignoring: flying,
            child: AnimatedBuilder(
              animation: ticks,
              child: _captions(context, plane),
              builder: (context, child) {
                final now = pose(widget), camera = now.camera;
                // The scroll view already shifts its content by the scroll.
                final shift =
                    camera.offset + Offset(0, scrolled) * camera.scale;
                return Opacity(
                  opacity: ((now.out - .45) / .55).clamp(0.0, 1.0),
                  child: Transform(
                    transform: Matrix4.identity()
                      ..translateByDouble(shift.dx, shift.dy, 0, 1)
                      ..scaleByDouble(camera.scale, camera.scale, 1, 1),
                    child: child,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _captions(BuildContext context, DeskPlane plane) =>
      ScrollConfiguration(
        // The next row peeks in instead. A bar would zoom along with the desk.
        behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
        child: SingleChildScrollView(
          controller: scroll,
          clipBehavior: Clip.none,
          child: SizedBox(
            height: plane.height,
            child: Material(
              type: MaterialType.transparency,
              child: Stack(
                children: [
                  for (var i = 0; i < versions.length; i++)
                    Positioned.fromRect(
                      rect: plane.cells[i],
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          border: i == originIndex
                              ? Border.all(
                                  color: mint.withValues(alpha: .5),
                                  width: 2,
                                )
                              : null,
                        ),
                        child: _caption(context, i),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _caption(BuildContext context, int i) => MergeSemantics(
    child: Semantics(
      button: true,
      selected: i == widget.index,
      // The drawing itself is only paint here.
      value: widget.takes[i].notes.map((note) => note.text).join('. '),
      child: InkWell(
        key: Key('open take $i'),
        onTap: () => widget.open(i),
        borderRadius: BorderRadius.circular(22),
        hoverColor: cream.withValues(alpha: .05),
        focusColor: cream.withValues(alpha: .1),
        highlightColor: cream.withValues(alpha: .05),
        splashColor: mint.withValues(alpha: .1),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(
            height: caption,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          widget.labels[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Study.of(
                            context,
                          ).title(20).copyWith(color: cream),
                        ),
                      ),
                      const SizedBox(width: 7),
                      const Icon(
                        Icons.north_east_rounded,
                        color: mint,
                        size: 17,
                      ),
                    ],
                  ),
                  // A sketch without a name of its own needs no second line.
                  if (widget.takes[i].result != widget.labels[i]) ...[
                    const SizedBox(height: 3),
                    Text(
                      !widget.takes[i].sketch &&
                              widget.takes.any(
                                (t) =>
                                    !t.sketch &&
                                    (t.from != widget.takes[i].from ||
                                        t.to != widget.takes[i].to),
                              )
                          ? '${widget.takes[i].from} → ${widget.takes[i].to} · ${widget.takes[i].result}'
                          : widget.takes[i].result,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: Study.reading,
                        color: mint,
                        fontSize: 16,
                        height: 1.25,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Draws each version once, straight through the camera, so lines and words
/// stay sharp at every distance.
class _PlaneArt extends CustomPainter {
  _PlaneArt(
    this.plane,
    this.versions,
    this.index,
    this.editorScale,
    this.pose,
    this.textScale,
    Listenable ticks,
  ) : super(repaint: ticks);
  final DeskPlane plane;
  final List<_Version> versions;
  final int index;
  final double editorScale, textScale;
  final _Pose Function() pose;

  @override
  void paint(Canvas canvas, Size size) {
    final now = pose();
    _grid(now).paint(canvas, size);
    for (var i = 0; i < versions.length; i++) {
      final place = now.camera.after(plane.homes[i]);
      final box = place.rect(versions[i].bounds.inflate(24));
      if (now.presence[i] <= 0 || !box.overlaps(Offset.zero & size)) continue;
      final faded = now.presence[i] < 1;
      if (faded) canvas.saveLayer(box, _alpha(now.presence[i]));
      _version(canvas, size, versions[i], place, now.glow[i], box);
      if (faded) canvas.restore();
    }
  }

  void _version(
    Canvas canvas,
    Size size,
    _Version version,
    Placement place,
    double glow,
    Rect box,
  ) {
    void draw(List<String> path) => MatArt(
      version.view,
      place.offset,
      place.scale,
      path: path,
      // The same rule as the editor, so names never jump at the handover.
      textScale: (textScale * .84 / place.scale).clamp(1.0, 1.4),
    ).paint(canvas, size);

    if (glow <= 0 || glow >= 1 || version.route.isEmpty) {
      draw(glow > 0 ? version.route : const []);
      return;
    }
    // Adding complementary weights leaves every identical pixel untouched.
    // Only the route's cables change color.
    canvas.saveLayer(box, Paint());
    canvas.saveLayer(box, _alpha(1 - glow));
    draw(const []);
    canvas.restore();
    canvas.saveLayer(box, _alpha(glow)..blendMode = BlendMode.plus);
    draw(version.route);
    canvas.restore();
    canvas.restore();
  }

  Paint _alpha(double a) => Paint()..color = Color.fromRGBO(0, 0, 0, a);

  /// The dots start on the editor's own grid and end on one that belongs to
  /// the plane, whichever version the camera visits.
  DeskGrid _grid(_Pose now) {
    const unit = 26.0, rest = 20.0;
    final near = (unit * editorScale).clamp(14.0, 55.0);
    final spacing = near * math.pow(rest / near, now.out);
    final home = plane.homes[index].offset;
    double settle(double x) => (x / rest).round() * rest - x;
    final nudge = Offset(settle(home.dx), settle(home.dy)) * now.out;
    return DeskGrid(now.camera(home) + nudge, spacing / unit);
  }

  @override
  bool shouldRepaint(_PlaneArt old) => true;
}
