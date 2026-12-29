/// What the harness needs from a model and from a clock.
library;

import 'dart:async';

/// The tutor owns the conversation. The helper only proposes parts.
enum Role { tutor, helper }

final class ModelRequest {
  const ModelRequest({
    required this.role,
    required this.model,
    required this.messages,
    required this.tools,
    required this.cancelled,
  });

  final Role role;
  final String model;

  /// Messages and tools in the chat completions format.
  final List<Map<String, Object?>> messages;
  final List<Map<String, Object?>> tools;

  /// Completes when nobody will use the answer any more.
  final Future<void> cancelled;
}

sealed class ModelEvent {
  const ModelEvent();
}

/// The first sign of generation, thinking included.
final class FirstToken extends ModelEvent {
  const FirstToken();
}

/// One complete tool call, sent as soon as its arguments are.
final class ToolCall extends ModelEvent {
  const ToolCall(this.id, this.name, this.arguments);

  final String id, name;

  /// JSON as the model wrote it. It may be malformed.
  final String arguments;
}

/// The end of a reply. A null means the provider did not say.
final class Finished extends ModelEvent {
  const Finished({this.provider, this.outputTokens, this.usd});

  final String? provider;
  final int? outputTokens;
  final double? usd;
}

/// Answers a request. An unavailable model is an error in the stream.
typedef Model = Stream<ModelEvent> Function(ModelRequest request);

abstract interface class Clock {
  Duration get now;
  Future<void> wait(Duration duration);
}

final class RealClock implements Clock {
  final _watch = Stopwatch()..start();

  @override
  Duration get now => _watch.elapsed;

  @override
  Future<void> wait(Duration duration) => Future.delayed(duration);
}

/// Time that only passes when everything is waiting for it, so a scripted run
/// is instant and gives the same timings on every machine.
final class VirtualClock implements Clock {
  final _waits = <({Duration at, Completer<void> done})>[];
  Duration _now = Duration.zero;

  @override
  Duration get now => _now;

  @override
  Future<void> wait(Duration duration) {
    final done = Completer<void>();
    _waits.add((at: _now + duration, done: done));
    return done.future;
  }

  Future<T> run<T>(Future<T> Function() body) async {
    var finished = false;
    final result = body().whenComplete(() => finished = true)..ignore();
    while (true) {
      // A timer fires after all work that needs no time.
      await Future<void>.delayed(Duration.zero);
      if (finished) return result;
      if (_waits.isEmpty) throw StateError('The run is stuck without a wait');
      final next = _waits.reduce((a, b) => b.at < a.at ? b : a);
      _waits.remove(next);
      _now = next.at;
      next.done.complete();
    }
  }
}
