import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

enum EntryDestination {
  setup(3000),
  connections(620),
  home(2280),
  lesson(740);

  const EntryDestination(this.milliseconds);
  final int milliseconds;
  Duration get duration => Duration(milliseconds: milliseconds);
  bool get continuous => this == setup || this == home;
}

/// Both painters use the actual destination's layout. This also accounts for
/// wrapping headings, safe areas and the stacked phone layout.
class EntryFlight extends InheritedWidget {
  const EntryFlight({
    required this.target,
    required this.destination,
    required this.time,
    required this.bounds,
    required this.returning,
    required super.child,
    super.key,
  });
  final GlobalKey target;
  final EntryDestination destination;
  final double time;
  final Rect? bounds;
  final bool returning;

  static EntryFlight? of(BuildContext context) {
    final flight = context.dependOnInheritedWidgetOfExactType<EntryFlight>();
    return flight == null || (!flight.returning && flight.time == 1)
        ? null
        : flight;
  }

  // Keep the desk measurable after arrival, including on an app restart.
  static GlobalKey? deskKey(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<EntryFlight>()?.target;

  bool get indoors => destination == EntryDestination.setup;
  double get camera => returning
      ? const Interval(.16, .79, curve: Curves.easeInOutSine).transform(time)
      : const Interval(.07, .90, curve: Curves.easeInOut).transform(time);
  double get land =>
      const Interval(.81, .98, curve: Curves.easeInOut).transform(time);

  static double deskScale(Size size) =>
      math.min(size.width / 340, size.height / 222);
  static Offset deskOrigin(Size size) {
    final scale = deskScale(size);
    return Offset(
      (size.width - 340 * scale) / 2,
      (size.height - 222 * scale) * .62,
    );
  }

  Offset get window =>
      bounds!.topLeft +
      deskOrigin(bounds!.size) +
      const Offset(67, 88) * deskScale(bounds!.size);
  double zoom(Size viewport) {
    final start =
        math.max(viewport.width / 77, viewport.height / 78) /
        deskScale(bounds!.size);
    return math.pow(start, 1 - camera).toDouble();
  }

  Offset center(Size size) =>
      Offset.lerp(size.center(Offset.zero), window, camera)!;
  double unit(Size size) => zoom(size) * deskScale(bounds!.size);

  @override
  bool updateShouldNotify(EntryFlight old) =>
      returning != old.returning ||
      time != old.time ||
      destination != old.destination ||
      bounds != old.bounds;
}

/// Keep the same child mounted through the final frame. Replacing a session
/// widget when the animation finishes could reopen a visit or a lesson.
class Arrival extends StatelessWidget {
  const Arrival({
    required this.destination,
    required this.progress,
    required this.child,
    super.key,
  });
  final EntryDestination destination;
  final Animation<double> progress;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: progress,
    child: child,
    builder: (context, child) {
      final t = MediaQuery.disableAnimationsOf(context) ? 1.0 : progress.value;
      final flight = EntryFlight.of(context);
      final edge = _RevealEdge(destination, t);
      final turning = !destination.continuous && t < 1;
      final matrix = Matrix4.identity();
      if (flight != null &&
          flight.indoors &&
          flight.bounds != null &&
          flight.time < 1) {
        final size = MediaQuery.sizeOf(context);
        final center = flight.center(size);
        final window = flight.window;
        matrix
          ..translateByDouble(center.dx, center.dy, 0, 1)
          ..scaleByDouble(flight.zoom(size), flight.zoom(size), 1, 1)
          ..translateByDouble(-window.dx, -window.dy, 0, 1);
      } else if (turning && destination == EntryDestination.lesson) {
        matrix.translateByDouble(
          85 * (1 - Curves.easeOutCubic.transform(t)),
          0,
          0,
          1,
        );
      }
      return IgnorePointer(
        ignoring: t < .9 || flight?.returning == true,
        child: CustomPaint(
          foregroundPainter: turning ? edge : null,
          child: ClipPath(
            clipper: turning ? _RevealClip(edge) : null,
            clipBehavior: turning ? Clip.antiAlias : Clip.none,
            child: Transform(transform: matrix, child: child),
          ),
        ),
      );
    },
  );
}

class _RevealClip extends CustomClipper<Path> {
  const _RevealClip(this.edge);
  final _RevealEdge edge;
  @override
  Path getClip(Size size) => edge.path(size);
  @override
  bool shouldReclip(_RevealClip old) => edge.shouldRepaint(old.edge);
}

class _RevealEdge extends CustomPainter {
  const _RevealEdge(this.destination, this.t);
  final EntryDestination destination;
  final double t;
  double get amount => Curves.easeInOut.transform(t);
  double get pulse => math.sin(amount * math.pi);

  Path path(Size size) {
    final w = size.width, h = size.height;
    if (destination == EntryDestination.connections) {
      return Path()..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: size.center(Offset.zero),
            width: (w + 36) * amount,
            height: h + 96,
          ),
          Radius.circular(42 * pulse),
        ),
      );
    }
    final x = (w + 100) * (1 - amount) - 50;
    return Path()
      ..moveTo(x, -50)
      ..quadraticBezierTo(x - 120 * pulse, h * .46, x + 24 * pulse, h + 50)
      ..lineTo(w + 110, h + 50)
      ..lineTo(w + 110, -50)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final shape = path(size);
    final color = destination == EntryDestination.lesson
        ? const Color(0xffffefd3)
        : const Color(0xff91e4cd);
    canvas.save();
    canvas.clipPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(Offset.zero & size),
        shape,
      ),
    );
    if (destination == EntryDestination.lesson) {
      final curl = Offset(-22 * pulse, 0);
      canvas.drawShadow(shape.shift(curl), Colors.black, 12 * pulse, false);
      canvas.drawPath(
        shape.shift(curl),
        Paint()..color = color.withValues(alpha: pulse * .88),
      );
    }
    for (final width in [33.0, 12.0, 3.0]) {
      canvas.drawPath(
        shape,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width * pulse * 2
          ..color = color.withValues(alpha: pulse * (width == 3 ? .94 : .17)),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RevealEdge old) =>
      old.t != t || old.destination != destination;
}
