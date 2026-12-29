import 'dart:async';
import 'dart:math' as math;

/// Tries something again by itself, ever less often, until it works.
class Backoff {
  static const _waits = [2, 4, 8, 15, 30];

  int _tries = 0;
  Timer? _next;

  /// Calls [again] later, unless a next try is already planned.
  void plan(void Function() again) {
    if (_next?.isActive == true) return;
    final wait = _waits[math.min(_tries++, _waits.length - 1)];
    _next = Timer(Duration(seconds: wait), again);
  }

  void cancel() => _next?.cancel();

  /// It worked, so the next failure is tried again soon.
  void done() {
    cancel();
    _tries = 0;
  }
}
