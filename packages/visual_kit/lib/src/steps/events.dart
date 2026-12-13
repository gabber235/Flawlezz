import 'package:flutter/foundation.dart';

/// Something the learner did in a visual, reported so the tutor can see it.
/// [toJson] gives the plain form sent to the tutor.
@immutable
sealed class VisualEvent {
  const VisualEvent({required this.at});

  /// Scene time in seconds when it happened.
  final double at;

  Map<String, Object?> toJson();
}

/// Why the visual moved to another part.
enum StepCause { start, next, previous, segment, playAgain, auto }

final class StepEvent extends VisualEvent {
  const StepEvent({
    required super.at,
    required this.from,
    required this.to,
    required this.cause,
  });
  final int from, to;
  final StepCause cause;

  @override
  Map<String, Object?> toJson() => {
    'type': 'step',
    'at': at,
    'from': from,
    'to': to,
    'cause': cause.name,
  };
}

final class PauseEvent extends VisualEvent {
  const PauseEvent({required super.at, required this.paused});
  final bool paused;

  @override
  Map<String, Object?> toJson() => {
    'type': paused ? 'pause' : 'play',
    'at': at,
  };
}

/// The learner grabbed an object and let go. [before] and [after] hold the
/// inputs the grab changed.
final class GrabEvent extends VisualEvent {
  const GrabEvent({
    required super.at,
    required this.grab,
    required this.part,
    required this.before,
    required this.after,
  });
  final String grab;
  final int part;
  final Map<String, double> before, after;

  @override
  Map<String, Object?> toJson() => {
    'type': 'grab',
    'at': at,
    'grab': grab,
    'part': part,
    'before': before,
    'after': after,
  };
}

/// The learner opened the visual full screen or went back to the chat.
final class ViewEvent extends VisualEvent {
  const ViewEvent({required super.at, required this.fullScreen});
  final bool fullScreen;

  @override
  Map<String, Object?> toJson() => {
    'type': fullScreen ? 'open' : 'close',
    'at': at,
  };
}
