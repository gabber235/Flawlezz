import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../stage/stage.dart';

/// Quiet life between steps: pure functions of the ambient clock
/// ([SceneView.ambient]), so a scene stays a function of its view and
/// everything stands still under reduced motion.
abstract final class Ambient {
  /// A slow shimmer between 0 and 1, different for each [seed].
  static double twinkle(double t, int seed, {double period = 4}) {
    final phase = _hash(seed) * 2 * math.pi;
    return .5 + .5 * math.sin(t * 2 * math.pi / period + phase);
  }

  /// A status light: mostly on, with short irregular blinks.
  static double flicker(double t, int seed) {
    final rate = 1.3 + _hash(seed + 7) * 1.4;
    final x = (t * rate + _hash(seed)) % 1;
    return x < .82 ? 1 : .25;
  }

  /// A gentle bob of [amplitude] units over [period] seconds.
  static double bob(
    double t, {
    double amplitude = 3,
    double period = 3.2,
    int seed = 0,
  }) => amplitude * math.sin(t * 2 * math.pi / period + _hash(seed) * 6.28);

  /// A position drifting right at [speed] units per second, wrapping within [span].
  static double drift(
    double t, {
    required double speed,
    required double span,
    double start = 0,
  }) => (start + t * speed) % span;

  /// An angle in radians turning at [turnsPerSecond].
  static double spin(double t, {double turnsPerSecond = .5}) =>
      t * turnsPerSecond * 2 * math.pi;

  static double _hash(int seed) {
    final x = math.sin(seed * 12.9898 + 78.233) * 43758.5453;
    return x - x.floorToDouble();
  }
}

/// Turns [child] around its centre, steadily (a motor, a fan).
class Spin extends StatelessWidget {
  const Spin({super.key, this.turnsPerSecond = .5, required this.child});
  final double turnsPerSecond;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = SceneView.of(context).ambient;
    return Transform.rotate(
      angle: Ambient.spin(t, turnsPerSecond: turnsPerSecond),
      child: child,
    );
  }
}

/// Floats [child] up and down a little (a buoy, a balloon).
class Bob extends StatelessWidget {
  const Bob({
    super.key,
    this.amplitude = 3,
    this.period = 3.2,
    this.seed = 0,
    required this.child,
  });
  final double amplitude, period;
  final int seed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = SceneView.of(context).ambient;
    return Transform.translate(
      offset: Offset(
        0,
        Ambient.bob(t, amplitude: amplitude, period: period, seed: seed),
      ),
      child: child,
    );
  }
}
