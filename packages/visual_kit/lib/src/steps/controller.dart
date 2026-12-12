import 'dart:async';
import 'dart:ui' show lerpDouble;

import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';

import 'events.dart';
import 'visual.dart';

/// The live state of one visual: which part plays, how far it is, whether it
/// is paused, and the current inputs. The step bar, grabbed objects, the
/// keyboard and the tutor all change the visual through this one object.
///
/// It owns no ticker: whoever shows the visual calls [advance] every frame,
/// so tests drive time exactly.
///
/// Steps follow the standard step bar: a part plays and waits at its end;
/// next and previous never jump while something moves, they run the current
/// part at [fastRate] to its end and then play the chosen part.
class SceneController extends ChangeNotifier {
  SceneController(this.spec, {bool reducedMotion = false})
    : _reducedMotion = reducedMotion,
      _values = {for (final i in spec.inputs) i.id: i.initial} {
    _from = Map.of(_values);
  }

  final VisualSpec spec;

  /// How much faster the current part runs while catching up to a chosen part.
  static const fastRate = 4.0;

  /// How long a finished part holds before auto advance moves on.
  static const autoHold = 2.6;

  /// How long a part takes under reduced motion: the scene shows its end state.
  static const reducedPartSeconds = .4;

  final _events = StreamController<VisualEvent>.broadcast();
  final List<VisualEvent> _log = [];

  bool _started = false;
  bool _reducedMotion;
  bool _auto = false;
  bool _blocked = false;
  bool _paused = false;
  bool _finished = false;
  double _time = 0;
  int _index = 0;
  double _partTime = 0;
  int? _pending;
  double _rate = 1;
  double? _holdLeft;

  final Map<String, double> _values;
  late Map<String, double> _from;
  bool _learnerSet = false;
  String? _grab;
  Map<String, double> _grabBefore = const {};

  /// Every event so far, oldest first.
  List<VisualEvent> get log => List.unmodifiable(_log);

  /// Events as they happen, for the host to pass on to the tutor.
  Stream<VisualEvent> get events => _events.stream;

  /// Scene time in seconds. Stops while paused or while the visual cannot be
  /// seen (the turn sideways prompt).
  double get time => _time;

  bool get started => _started;
  bool get paused => _paused;
  bool get reducedMotion => _reducedMotion;
  set reducedMotion(bool v) {
    if (v == _reducedMotion) return;
    _reducedMotion = v;
    notifyListeners();
  }

  /// Auto advance: a finished part moves on after [autoHold] seconds. The
  /// tutor's switch; off by default.
  bool get auto => _auto;
  set auto(bool v) {
    _auto = v;
    _holdLeft = v && _finished ? autoHold : null;
    notifyListeners();
  }

  /// True while the visual is hidden behind the turn sideways prompt; time
  /// stands still.
  bool get blocked => _blocked;
  set blocked(bool v) {
    if (v == _blocked) return;
    _blocked = v;
    notifyListeners();
  }

  // Parts.

  int get partCount => spec.parts.length;

  /// The part that plays now. While catching up, this is still the old part;
  /// [shownPart] is the one the learner chose.
  int get part => _index;

  /// The part the step bar shows as current.
  int get shownPart => _pending ?? _index;

  /// Seconds into the current part.
  double get partTime => _partTime;

  /// Whether the current part reached its end and waits.
  bool get finished => _finished;

  /// Whether the scene runs fast to catch up with a chosen part.
  bool get catchingUp => _pending != null;

  bool get isLast => shownPart == partCount - 1;

  /// The length of part [i] at the current inputs.
  double partSeconds(int i) {
    if (_reducedMotion) return reducedPartSeconds;
    final custom = spec.partSeconds;
    if (custom != null && i == _index) return custom(i, _settled);
    if (custom != null) return custom(i, input);
    return spec.parts[i].seconds;
  }

  /// How far the current part is, 0 to 1.
  double get partProgress =>
      partCount == 0 ? 0 : (_partTime / partSeconds(_index)).clamp(0.0, 1.0);

  /// How full segment [k] of the step bar is, 0 to 1. Past parts are full.
  double segmentFill(int k) {
    final shown = shownPart;
    if (k < shown) return 1;
    if (k > shown) return 0;
    if (_pending != null && _pending != _index) return 0;
    return _finished ? 1 : partProgress;
  }

  // Inputs.

  /// The current value of input [id], including a part gliding it to a new value.
  double input(String id) {
    final target = _target(id);
    if (target == null) return _value(id);
    final settle = spec.parts[_index].settle;
    if (_reducedMotion || settle == 0) return target;
    final f = Curves.easeInOutCubic.transform(
      (_partTime / settle).clamp(0.0, 1.0),
    );
    return lerpDouble(_from[id] ?? target, target, f)!;
  }

  /// Whether the learner (or the tutor) set the inputs by hand in this part,
  /// overriding the values the part would glide to.
  bool get learnerSet => _learnerSet;

  /// The grab in progress, if any.
  String? get grabbing => _grab;

  /// Whether the learner ever grabbed [grab]. Its hint shows until then.
  bool wasGrabbed(String grab) => _everGrabbed.contains(grab);
  final Set<String> _everGrabbed = {};

  double _value(String id) {
    final v = _values[id];
    if (v == null) spec.input(id); // throws a readable error for unknown ids
    return v!;
  }

  double? _target(String id) {
    if (partCount == 0 || _learnerSet) return null;
    return spec.parts[_index].inputs[id];
  }

  /// Inputs as they will be once the current part settles.
  double _settled(String id) => _target(id) ?? _value(id);

  void _commitInputs() {
    for (final id in _values.keys.toList()) {
      _values[id] = input(id);
    }
  }

  /// Sets an input, clamped and snapped. Overrides what the current part
  /// would glide it to. Used by grabbed objects and by the tutor.
  void setInput(String id, double value) {
    final spec = this.spec.input(id);
    if (!_learnerSet) {
      _commitInputs();
      _learnerSet = true;
    }
    final v = spec.clamp(value);
    if (_values[id] == v) return;
    _values[id] = v;
    notifyListeners();
  }

  /// The learner took hold of grabbable [grab].
  void beginGrab(String grab) {
    _commitInputs();
    _learnerSet = true;
    _grab = grab;
    _everGrabbed.add(grab);
    _grabBefore = Map.of(_values);
    notifyListeners();
  }

  /// The learner let go. Reports the grab, and replays the part with the new
  /// values when the part asks for it.
  void endGrab() {
    final grab = _grab;
    if (grab == null) return;
    _grab = null;
    final changed = [
      for (final id in _values.keys)
        if (_values[id] != _grabBefore[id]) id,
    ];
    _emit(
      GrabEvent(
        at: _time,
        grab: grab,
        part: _index,
        before: {for (final id in changed) id: _grabBefore[id]!},
        after: {for (final id in changed) id: _values[id]!},
      ),
    );
    if (partCount > 0 && spec.parts[_index].replayOnGrab) {
      _pending = null;
      _rate = 1;
      _holdLeft = null;
      _finished = false;
      _partTime = spec.parts[_index].settle;
      if (_paused) _setPaused(false);
    }
    notifyListeners();
  }

  // Playback.

  /// Starts the first part. Call once, when the visual first shows.
  void start() {
    if (_started) return;
    _started = true;
    if (partCount > 0) {
      _emit(StepEvent(at: _time, from: 0, to: 0, cause: StepCause.start));
      _enter(0);
    }
    notifyListeners();
  }

  void next() {
    if (shownPart < partCount - 1) {
      _go(shownPart + 1, StepCause.next, fast: true);
    }
  }

  void previous() {
    if (shownPart > 0) _go(shownPart - 1, StepCause.previous, fast: true);
  }

  /// A tap on segment [k] of the step bar.
  void seek(int k) => _go(k, StepCause.segment, fast: true);

  /// The main button: pause and resume while a part plays; once it waits at
  /// its end, play the next part (or the first again after the last).
  void playPause() {
    if (_finished && _pending == null) {
      if (_index == partCount - 1) {
        _go(0, StepCause.playAgain, fast: false);
      } else {
        _go(_index + 1, StepCause.next, fast: false);
      }
      return;
    }
    _setPaused(!_paused);
    notifyListeners();
  }

  /// Moves time on by [seconds] of wall time.
  void advance(double seconds) {
    if (!_started || _paused || _blocked || seconds <= 0) return;
    _time += seconds;
    if (partCount > 0) {
      if (!_finished) {
        _partTime += seconds * _rate;
        final len = partSeconds(_index);
        if (_partTime >= len) {
          final pending = _pending;
          if (pending != null) {
            _enter(pending);
          } else {
            _partTime = len;
            _finished = true;
            _holdLeft = _auto && _index < partCount - 1 ? autoHold : null;
          }
        }
      } else if (_holdLeft != null) {
        _holdLeft = _holdLeft! - seconds;
        if (_holdLeft! <= 0) _go(_index + 1, StepCause.auto, fast: false);
      }
    }
    notifyListeners();
  }

  void _go(int i, StepCause cause, {required bool fast}) {
    if (partCount == 0) return;
    final to = i.clamp(0, partCount - 1);
    if (_paused) _setPaused(false);
    _emit(StepEvent(at: _time, from: shownPart, to: to, cause: cause));
    final playing = !_finished && _partTime > 0;
    if (fast && playing && !_reducedMotion) {
      _pending = to;
      _rate = fastRate;
    } else {
      _enter(to);
    }
    notifyListeners();
  }

  void _enter(int i) {
    _commitInputs();
    _from = Map.of(_values);
    _index = i;
    _partTime = 0;
    _finished = false;
    _pending = null;
    _rate = 1;
    _holdLeft = null;
    _learnerSet = false;
  }

  void _setPaused(bool v) {
    _paused = v;
    _emit(PauseEvent(at: _time, paused: v));
  }

  /// Records that the learner opened the visual full screen or closed it.
  void reportView({required bool fullScreen}) =>
      _emit(ViewEvent(at: _time, fullScreen: fullScreen));

  /// Reports an event that happened in another presentation of this visual
  /// (the full screen view opened from a chat card), so one stream carries all.
  void relay(VisualEvent e) => _emit(e);

  void _emit(VisualEvent e) {
    _log.add(e);
    _events.add(e);
  }

  @override
  void dispose() {
    _events.close();
    super.dispose();
  }
}
