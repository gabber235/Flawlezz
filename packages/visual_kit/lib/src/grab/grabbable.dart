import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../stage/place.dart';
import '../stage/stage.dart';
import '../steps/controller.dart';

enum _RuleKind { line, polar, path }

/// How dragging an object changes the scene's inputs. Plain data: the kit
/// maps the pointer to values, clamps them to their [InputSpec] and reports
/// the grab, so scenes never handle pointers themselves.
@immutable
class GrabRule {
  /// Dragging along the line from [from] to [to] (scene units) moves [input]
  /// from its minimum at [from] to its maximum at [to]. A vertical threshold
  /// line, a slider-like track, a sun moving along the year.
  const GrabRule.line({
    required this.input,
    required this.from,
    required this.to,
  }) : _kind = _RuleKind.line,
       pivot = Offset.zero,
       radiusInput = null,
       unitsPerValue = 1,
       magnets = const [],
       points = const [],
       values = const [];

  /// Dragging along any path: [points] are where the object sits when
  /// [input] has each of [values]. The pointer is matched to the nearest
  /// point on the path, so the object follows the drag along a curve, an
  /// arc or a straight line alike.
  const GrabRule.path({
    required this.input,
    required this.points,
    required this.values,
  }) : _kind = _RuleKind.path,
       from = Offset.zero,
       to = Offset.zero,
       pivot = Offset.zero,
       radiusInput = null,
       unitsPerValue = 1,
       magnets = const [];

  /// Dragging around [pivot] sets [input] to the angle in degrees (0 to the
  /// right, 90 straight up), and [radiusInput], if given, to the distance
  /// from the pivot divided by [unitsPerValue]. Angles within 1.5 degrees of
  /// one of [magnets] snap to it. A cannon's aim and power, a clock hand.
  const GrabRule.polar({
    required this.input,
    required this.pivot,
    this.radiusInput,
    this.unitsPerValue = 1,
    this.magnets = const [],
  }) : _kind = _RuleKind.polar,
       from = Offset.zero,
       to = Offset.zero,
       points = const [],
       values = const [];

  final _RuleKind _kind;
  final String input;
  final Offset from, to, pivot;
  final String? radiusInput;
  final double unitsPerValue;
  final List<double> magnets;
  final List<Offset> points;
  final List<double> values;

  /// The inputs this rule writes.
  List<String> get inputs => [input, ?radiusInput];

  void apply(SceneController c, Offset p) {
    switch (_kind) {
      case _RuleKind.line:
        final spec = c.spec.input(input);
        final d = to - from;
        final t = d.distanceSquared == 0
            ? 0.0
            : (((p - from).dx * d.dx + (p - from).dy * d.dy) /
                      d.distanceSquared)
                  .clamp(0.0, 1.0);
        c.setInput(input, spec.min + t * (spec.max - spec.min));
      case _RuleKind.polar:
        var a = math.atan2(pivot.dy - p.dy, p.dx - pivot.dx) * 180 / math.pi;
        for (final m in magnets) {
          if ((a - m).abs() < 1.5) a = m;
        }
        c.setInput(input, a);
        final r = radiusInput;
        if (r != null) c.setInput(r, (p - pivot).distance / unitsPerValue);
      case _RuleKind.path:
        if (points.isEmpty) return;
        var best = values.first;
        var bestD = double.infinity;
        for (var i = 0; i + 1 < points.length; i++) {
          final a = points[i], d = points[i + 1] - a;
          final t = d.distanceSquared == 0
              ? 0.0
              : (((p - a).dx * d.dx + (p - a).dy * d.dy) / d.distanceSquared)
                    .clamp(0.0, 1.0);
          final dist = (a + d * t - p).distanceSquared;
          if (dist < bestD) {
            bestD = dist;
            best = values[i] + (values[i + 1] - values[i]) * t;
          }
        }
        if (points.length == 1) best = values.first;
        c.setInput(input, best);
    }
  }

  /// One keyboard step: up and right raise the main input, and for a polar
  /// rule left and right change the radius input.
  void nudge(SceneController c, LogicalKeyboardKey key) {
    double stepOf(String id) {
      final s = c.spec.input(id);
      return s.step > 0 ? s.step : (s.max - s.min) / 50;
    }

    final up = key == LogicalKeyboardKey.arrowUp,
        down = key == LogicalKeyboardKey.arrowDown;
    final right = key == LogicalKeyboardKey.arrowRight,
        left = key == LogicalKeyboardKey.arrowLeft;
    final r = radiusInput;
    if (_kind == _RuleKind.polar && r != null && (left || right)) {
      c.setInput(r, c.input(r) + (right ? 1 : -1) * stepOf(r));
    } else if (up || down || left || right) {
      c.setInput(
        input,
        c.input(input) + (up || right ? 1 : -1) * stepOf(input),
      );
    }
  }

  SystemMouseCursor get cursor => switch (_kind) {
    _RuleKind.line when (to - from).dx.abs() < (to - from).dy.abs() =>
      SystemMouseCursors.resizeUpDown,
    _RuleKind.line => SystemMouseCursors.resizeLeftRight,
    _RuleKind.polar || _RuleKind.path => SystemMouseCursors.grab,
  };
}

/// An object in the scene the learner can take hold of: a threshold line's
/// grip, a cannon's arrow, the sun. Put it where the handle is drawn
/// ([x], [y], scene units); [child] is the handle itself, centred there.
///
/// Until the learner first grabs it, a quiet pulsing ring and the [hint]
/// show that it can be moved. Every grab is reported to the controller,
/// which tells the tutor. It also takes the keyboard: arrows move it, Enter
/// lets go.
class Grabbable extends StatefulWidget {
  const Grabbable({
    super.key,
    required this.id,
    required this.rule,
    required this.x,
    required this.y,
    required this.child,
    this.hint,
    this.hintAnchor = Alignment.bottomCenter,
    this.hintOffset = const Offset(0, -26),
    this.ring,
    this.ringRadius = 16,
    this.reach = 28,
  });

  /// Names the grab in events, for example "threshold".
  final String id;
  final GrabRule rule;
  final double x, y;
  final Widget child;

  /// A short quiet hint, for example "drag to aim". Hidden after the first grab.
  final String? hint;

  /// Where the hint sits relative to the handle.
  final Alignment hintAnchor;
  final Offset hintOffset;

  /// Colour of the hint ring; the stage's gold by default.
  final Color? ring;
  final double ringRadius;

  /// Radius of the touch area around the handle, in units. At least 22 px
  /// on a phone either way.
  final double reach;

  @override
  State<Grabbable> createState() => _GrabbableState();
}

class _GrabbableState extends State<Grabbable> {
  final _focus = FocusNode();
  bool _focused = false;
  bool _dragging = false;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  final _handleKey = GlobalKey();

  /// The pointer in scene units, from the handle's own box (centred on x, y).
  Offset _scenePoint(Offset global) {
    final box = _handleKey.currentContext!.findRenderObject()! as RenderBox;
    final local = box.globalToLocal(global);
    return Offset(widget.x, widget.y) + local - box.size.center(Offset.zero);
  }

  @override
  Widget build(BuildContext context) {
    final view = SceneView.of(context);
    final c = view.controller;
    final p = view.palette;
    final reach = math.max(widget.reach, 22 / view.layout.scale);
    final hinting = !c.wasGrabbed(widget.id) && !view.compact;
    final ring = widget.ring ?? p.gold;
    final pulse = view.reducedMotion ? .35 : (view.ambient / 1.8) % 1;

    Widget handle = SizedBox(
      key: _handleKey,
      width: reach * 2,
      height: reach * 2,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          if (hinting)
            IgnorePointer(
              child: CustomPaint(
                size: Size.square(widget.ringRadius * 2),
                painter: _RingPainter(
                  ring,
                  widget.ringRadius * (1 + 1.2 * pulse),
                  (1 - pulse) * .8,
                ),
              ),
            ),
          widget.child,
          if (_focused)
            IgnorePointer(
              child: CustomPaint(
                size: Size.square(widget.ringRadius * 2),
                painter: _RingPainter(p.ink, widget.ringRadius * 1.35, 1),
              ),
            ),
        ],
      ),
    );

    handle = Semantics(
      slider: true,
      label: widget.hint ?? widget.id,
      value: widget.rule.inputs
          .map((i) => '$i ${c.input(i).round()}')
          .join(', '),
      child: Focus(
        focusNode: _focus,
        onFocusChange: (f) {
          setState(() => _focused = f);
          if (!f) c.endGrab();
        },
        onKeyEvent: (node, e) {
          if (e is KeyUpEvent) return KeyEventResult.ignored;
          final k = e.logicalKey;
          if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.space) {
            c.endGrab();
            return KeyEventResult.handled;
          }
          if ({
            LogicalKeyboardKey.arrowUp,
            LogicalKeyboardKey.arrowDown,
            LogicalKeyboardKey.arrowLeft,
            LogicalKeyboardKey.arrowRight,
          }.contains(k)) {
            if (c.grabbing != widget.id) c.beginGrab(widget.id);
            widget.rule.nudge(c, k);
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: MouseRegion(
          cursor: _dragging ? SystemMouseCursors.grabbing : widget.rule.cursor,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            dragStartBehavior: DragStartBehavior.down,
            onPanStart: (d) {
              setState(() => _dragging = true);
              c.beginGrab(widget.id);
              widget.rule.apply(c, _scenePoint(d.globalPosition));
            },
            onPanUpdate: (d) =>
                widget.rule.apply(c, _scenePoint(d.globalPosition)),
            onPanEnd: (_) {
              setState(() => _dragging = false);
              c.endGrab();
            },
            onPanCancel: () {
              setState(() => _dragging = false);
              c.endGrab();
            },
            child: handle,
          ),
        ),
      ),
    );

    final hint = widget.hint;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (hinting && hint != null)
          SceneText(
            hint,
            x: widget.x + widget.hintOffset.dx,
            y: widget.y + widget.hintOffset.dy,
            anchor: widget.hintAnchor,
            role: TextRole.label,
            color: p.isNight ? Color.lerp(ring, p.ink, .45) : p.inkSoft,
          ),
        Place(x: widget.x, y: widget.y, child: handle),
      ],
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.color, this.radius, this.alpha);
  final Color color;
  final double radius, alpha;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawCircle(
      size.center(Offset.zero),
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = color.withValues(alpha: alpha.clamp(0, 1)),
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.radius != radius || old.alpha != alpha || old.color != color;
}
