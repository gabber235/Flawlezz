/// Runs untrusted requests in an isolate that can be stopped and replaced.
library;

import 'dart:async';
import 'dart:collection';
import 'dart:isolate';

sealed class Result<T> {
  const Result();
}

final class Done<T> extends Result<T> {
  const Done(this.value);

  final T value;
}

final class Refused extends Result<Never> {
  const Refused(this.why, this.message);

  final Refusal why;
  final String message;

  @override
  String toString() => '${why.name}: $message';
}

enum Refusal {
  /// The request is wrong. The author can act on the message.
  invalid,

  /// The scene has no usable values for it now.
  unavailable,

  /// The scene or conversation moved on. Drop it or plan again.
  stale,

  /// The learner is holding the scene. Ask again after the gesture.
  held,

  /// Too much is waiting already.
  busy,

  timedOut,
  cancelled,

  /// The isolate crashed or gave an unusable answer.
  failed,
}

/// What the isolate does with one request. It must be a top-level or static
/// function, and its requests and answers must be sendable.
typedef Work = Object? Function(Object? request);

final class Task {
  Task._(this._owner, this._request);

  final Supervisor _owner;
  final Object? _request;
  final _result = Completer<Result<Object?>>();

  /// Always completes, and never with an error.
  Future<Result<Object?>> get result => _result.future;

  /// Gives up on the answer. Does nothing once there is a result.
  void cancel() => _owner._cancel(this);

  void _finish(Result<Object?> result) {
    if (!_result.isCompleted) _result.complete(result);
  }
}

/// Owns one isolate that handles one request at a time.
///
/// The isolate starts with the first request and stays for the next ones. A
/// request that takes longer than [limit], starting included, costs only
/// itself: its isolate is killed and the next request gets a new one. Call
/// [close] when done, since an idle isolate keeps running.
final class Supervisor {
  Supervisor(
    this._work, {
    this.limit = const Duration(seconds: 2),
    this.maxWaiting = 8,
  });

  final Work _work;
  final Duration limit;
  final int maxWaiting;

  final _waiting = ListQueue<Task>();
  Task? _active;
  Timer? _timer;
  bool _closed = false;

  // One generation of the isolate. The port identifies it.
  ReceivePort? _port;
  SendPort? _inbox;
  Isolate? _isolate;

  Task run(Object? request) {
    final task = Task._(this, request);
    if (_closed) {
      task._finish(_noLongerNeeded);
    } else if (_active != null && _waiting.length >= maxWaiting) {
      task._finish(
        const Refused(Refusal.busy, 'Too many calculations are waiting'),
      );
    } else {
      _waiting.add(task);
      _next();
    }
    return task;
  }

  /// Kills the isolate and cancels everything outstanding.
  void close() {
    _closed = true;
    _abandon();
    _timer?.cancel();
    _active?._finish(_noLongerNeeded);
    _active = null;
    for (final task in _waiting) {
      task._finish(_noLongerNeeded);
    }
    _waiting.clear();
  }

  static const _noLongerNeeded = Refused(
    Refusal.cancelled,
    'This is no longer needed',
  );

  // A running request keeps its place until it ends or runs out of time.
  // Killing it here would restart the isolate for every step of a gesture.
  void _cancel(Task task) {
    _waiting.remove(task);
    task._finish(_noLongerNeeded);
  }

  void _next() {
    if (_active != null || _waiting.isEmpty) return;
    _active = _waiting.removeFirst();
    _timer = Timer(limit, () {
      _abandon();
      _finish(const Refused(Refusal.timedOut, 'This took too long'));
    });
    if (_inbox == null) {
      unawaited(_start());
    } else {
      _send();
    }
  }

  void _finish(Result<Object?> result) {
    _timer?.cancel();
    final task = _active;
    _active = null;
    task?._finish(result);
    _next();
  }

  void _send() {
    try {
      _inbox!.send(_active!._request);
    } on ArgumentError catch (error) {
      _finish(Refused(Refusal.failed, 'This cannot be sent: $error'));
    }
  }

  Future<void> _start() async {
    final port = _port = ReceivePort();
    port.listen((message) => _receive(port, message));
    try {
      final isolate = await Isolate.spawn(
        _serve,
        (port.sendPort, _work),
        onError: port.sendPort,
        onExit: port.sendPort,
        debugName: 'recipes',
      );
      if (identical(_port, port)) {
        _isolate = isolate;
      } else {
        isolate.kill(priority: Isolate.immediate);
      }
    } catch (error) {
      if (!identical(_port, port)) return;
      _abandon();
      _finish(Refused(Refusal.failed, 'The isolate did not start: $error'));
    }
  }

  void _receive(ReceivePort port, Object? message) {
    if (!identical(_port, port)) return;
    switch (message) {
      case final SendPort inbox:
        _inbox = inbox;
        if (_active != null) _send();
      case _Answer(:final value):
        _finish(Done(value));
      default:
        _abandon();
        _finish(
          Refused(Refusal.failed, switch (message) {
            [final error, ...] => 'The isolate failed: $error',
            _ => 'The isolate stopped',
          }),
        );
    }
  }

  void _abandon() {
    _port?.close();
    _isolate?.kill(priority: Isolate.immediate);
    _port = null;
    _inbox = null;
    _isolate = null;
  }
}

final class _Answer {
  const _Answer(this.value);

  final Object? value;
}

void _serve((SendPort, Work) setup) {
  final (host, work) = setup;
  final inbox = ReceivePort();
  host.send(inbox.sendPort);
  inbox.listen((request) => host.send(_Answer(work(request))));
}
