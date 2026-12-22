import 'package:flutter/foundation.dart';

/// One part of a stepped visual: a stretch of motion that plays, then waits
/// at its end until the learner moves on.
@immutable
class StepPart {
  const StepPart(
    this.name, {
    required this.seconds,
    this.inputs = const {},
    this.settle = 0,
    this.replayOnGrab = false,
  }) : assert(seconds > 0),
       assert(settle >= 0 && settle <= seconds);

  /// Shown in the step bar and read by screen readers.
  final String name;

  /// How long the part plays at normal speed.
  final double seconds;

  /// Values this part moves the scene's inputs to, as if the tutor dragged
  /// them. They glide there over [settle] seconds from where they were, unless
  /// the learner grabs something first.
  final Map<String, double> inputs;

  /// How long the inputs take to reach [inputs] at the start of the part.
  final double settle;

  /// When the learner lets go of a grabbed object, play this part again from
  /// [settle] with the learner's values, so they see what their change does.
  final bool replayOnGrab;
}

/// A value of the scene the learner or the tutor can change: a threshold, an
/// angle, a speed. Values are clamped to [min, max] and snapped to [step].
@immutable
class InputSpec {
  const InputSpec(
    this.id, {
    required this.min,
    required this.max,
    required this.initial,
    this.step = 0,
    this.label,
  }) : assert(min <= initial && initial <= max);

  final String id;
  final double min, max, initial;

  /// Snap size; 0 keeps values continuous.
  final double step;

  /// How the tutor and screen readers name the value, for example "angle".
  final String? label;

  double clamp(double v) {
    var x = v.clamp(min, max).toDouble();
    if (step > 0) x = (min + ((x - min) / step).round() * step).clamp(min, max);
    return x;
  }
}

/// Reads the current value of an input by id.
typedef InputReader = double Function(String id);

/// Everything a visual declares before it is drawn: its parts and inputs.
/// Plain data, so a tutor program can return one.
@immutable
class VisualSpec {
  const VisualSpec({
    required this.title,
    this.parts = const [],
    this.inputs = const [],
    this.partSeconds,
    this.big = true,
  });

  /// What the visual shows, in a few words. Used for the card and screen readers.
  final String title;

  final List<StepPart> parts;
  final List<InputSpec> inputs;

  /// The length of a part when it depends on the inputs (a ball flies longer
  /// when thrown steeper). Defaults to [StepPart.seconds].
  final double Function(int part, InputReader input)? partSeconds;

  /// A full illustrated scene that needs a wide screen. Phones held upright
  /// show the turn sideways prompt instead.
  final bool big;

  bool get stepped => parts.isNotEmpty;

  InputSpec input(String id) => inputs.firstWhere(
    (i) => i.id == id,
    orElse: () => throw ArgumentError.value(
      id,
      'id',
      'not an input of "$title"; declared inputs: ${inputs.map((i) => i.id).join(', ')}',
    ),
  );
}
