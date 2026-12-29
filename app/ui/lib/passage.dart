import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'lesson_ink.dart';
import 'study.dart';

/// Where the learner is. [between] is the wait after leaving a lesson.
enum Place { launch, home, lesson, between, elsewhere }

/// The card or row that is about to open a lesson. The lesson grows out of it.
class SettingOff extends Notification {
  const SettingOff(this.from);
  final Rect from;

  static void at(BuildContext context) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    SettingOff(box.localToGlobal(Offset.zero) & box.size).dispatch(context);
  }
}

/// Carries the learner between Home and a lesson. The page they leave stays
/// in view as a picture until the next one is there, so its own state can go.
class Passage extends StatefulWidget {
  const Passage({super.key, required this.place, required this.child});
  final Place place;
  final Widget child;

  @override
  State<Passage> createState() => _PassageState();
}

class _PassageState extends State<Passage> with SingleTickerProviderStateMixin {
  static const _out = Duration(milliseconds: 400);
  static const _back = Duration(milliseconds: 300);

  late final travel = AnimationController(vsync: this, value: 1)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) setState(_forget);
    });
  final page = GlobalKey();
  ui.Image? left;
  Rect? from;

  /// The page left behind only fades, without a direction.
  bool fading = false;

  /// Shown when the wait after leaving takes long enough to notice.
  Timer? patience;
  bool waiting = false;

  @override
  void didUpdateWidget(Passage old) {
    super.didUpdateWidget(old);
    if (widget.place == old.place) return;
    final still = MediaQuery.disableAnimationsOf(context);
    switch ((old.place, widget.place)) {
      case (Place.home, Place.lesson):
        if (!still) _go(_out);
      case (Place.lesson, Place.between):
        travel.value = 1;
        _picture();
        patience = Timer(const Duration(milliseconds: 500), () {
          setState(() => waiting = true);
        });
      case (Place.lesson, Place.home):
        if (!still) _go(_back);
      case (Place.launch, _):
        if (!still) {
          _go(_back);
          fading = true;
        }
      case (Place.between, Place.home) when !still && left != null:
        _wait();
        travel
          ..duration = _back
          ..forward(from: 0);
      default:
        travel.value = 1;
        _forget();
    }
  }

  void _go(Duration duration) {
    _picture();
    travel
      ..duration = duration
      ..forward(from: 0);
  }

  void _picture() {
    _forget();
    final page = this.page.currentContext?.findRenderObject();
    if (page is! RenderRepaintBoundary || !page.hasSize) return;
    // Not painted yet: there is nothing to keep.
    if (kDebugMode && page.debugNeedsPaint) return;
    left = page.toImageSync(pixelRatio: MediaQuery.devicePixelRatioOf(context));
  }

  void _wait() {
    patience?.cancel();
    patience = null;
    waiting = false;
  }

  void _forget() {
    _wait();
    fading = false;
    left?.dispose();
    left = null;
  }

  @override
  void dispose() {
    _forget();
    travel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entering = widget.place == Place.lesson && !fading;
    final picture = left == null
        ? null
        : Positioned.fill(
            key: const ValueKey('left behind'),
            child: ExcludeSemantics(
              // Only a lesson that is still closing holds taps back. Otherwise
              // they belong to the page that is arriving.
              child: IgnorePointer(
                ignoring: widget.place != Place.between,
                child: AbsorbPointer(
                  child: AnimatedBuilder(
                    animation: travel,
                    child: RawImage(image: left, fit: BoxFit.fill),
                    builder: (context, image) =>
                        entering ? _recede(image!) : _shrink(image!),
                  ),
                ),
              ),
            ),
          );
    return NotificationListener<SettingOff>(
      onNotification: (setting) {
        final box = context.findRenderObject()! as RenderBox;
        from = box.globalToLocal(setting.from.topLeft) & setting.from.size;
        return true;
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (entering) ?picture,
          Positioned.fill(
            key: const ValueKey('page'),
            child: RepaintBoundary(
              key: page,
              child: AnimatedBuilder(
                animation: travel,
                child: widget.child,
                builder: (context, child) => IgnorePointer(
                  // Until the page that arrives can be seen.
                  ignoring: travel.isAnimating && travel.value < .3,
                  child: _arrive(entering, child!),
                ),
              ),
            ),
          ),
          if (!entering) ?picture,
          if (waiting)
            const Positioned(
              key: ValueKey('waiting'),
              left: 0,
              right: 0,
              bottom: 26,
              child: Center(child: _Waiting()),
            ),
        ],
      ),
    );
  }

  double _part(double start, double end, Curve curve) =>
      Interval(start, end, curve: curve).transform(travel.value);

  /// The same widgets in the same order at rest and on the way, so arriving
  /// never rebuilds the page.
  Widget _arrive(bool entering, Widget child) {
    final moving = travel.value < 1;
    final growing = entering && moving;
    return ClipPath(
      clipper: growing
          ? _Opening(from, _part(0, .86, Curves.easeInOutCubicEmphasized))
          : null,
      clipBehavior: growing ? Clip.antiAlias : Clip.none,
      child: Opacity(
        opacity: growing ? _part(0, .3, Curves.easeOut) : 1,
        child: Transform.scale(
          scale: !moving || entering || fading
              ? 1
              : 1.025 - .025 * _part(0, 1, Curves.easeOutCubic),
          child: child,
        ),
      ),
    );
  }

  /// Home, falling back behind the lesson.
  Widget _recede(Widget image) {
    final t = _part(0, .8, Curves.easeInOut);
    return Stack(
      fit: StackFit.expand,
      children: [
        Transform.scale(scale: 1 + .03 * t, child: image),
        ColoredBox(color: const Color(0xff10383d).withValues(alpha: .5 * t)),
      ],
    );
  }

  /// The lesson, closing back into the card it came from.
  Widget _shrink(Widget image) {
    if (travel.value == 1) return image;
    if (fading) {
      return Opacity(opacity: 1 - _part(0, .8, Curves.easeInOut), child: image);
    }
    return Opacity(
      opacity: 1 - _part(.45, 1, Curves.easeInOut),
      child: ClipPath(
        clipper: _Opening(from, 1 - _part(0, 1, Curves.easeInOutCubic)),
        child: image,
      ),
    );
  }
}

class _Opening extends CustomClipper<Path> {
  const _Opening(this.from, this.t);
  final Rect? from;
  final double t;

  @override
  Path getClip(Size size) {
    final whole = Offset.zero & size;
    final card =
        from?.intersect(whole) ??
        Rect.fromCenter(
          center: whole.center,
          width: size.width * .6,
          height: size.height * .4,
        );
    final start = card.isEmpty ? whole.deflate(size.shortestSide * .3) : card;
    return Path()..addRRect(
      RRect.fromRectAndRadius(
        Rect.lerp(start, whole, t)!,
        Radius.circular(24 * math.min(1, (1 - t) * 3)),
      ),
    );
  }

  @override
  bool shouldReclip(_Opening old) => old.t != t || old.from != from;
}

class _Waiting extends StatelessWidget {
  const _Waiting();

  @override
  Widget build(BuildContext context) => Theme(
    data: const Study.board().theme,
    child: Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xff10383d),
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Padding(
          padding: EdgeInsets.fromLTRB(14, 4, 20, 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              WritingPencil(width: 56),
              SizedBox(width: 8),
              Text(
                'Returning to Home…',
                style: TextStyle(
                  fontFamily: Study.reading,
                  color: Color(0xfffff3dc),
                  fontSize: 16,
                  decoration: TextDecoration.none,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
