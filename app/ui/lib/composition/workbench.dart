import 'dart:async';
import 'dart:developer' show TimelineTask;
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'lesson_turn.dart';
import '../study.dart';
import 'bench/circuit.dart';
import 'bench/craft.dart';
import 'bench/mat.dart';
import 'bench/plot.dart';
import 'bench/tutor.dart';
import 'engine.dart';

/// A circuit the learner can rewire, predict, measure and listen to, together
/// with a scripted tutor. The tutor makes no model calls.
class CircuitWorkbench extends StatefulWidget {
  const CircuitWorkbench({
    super.key,
    this.onTone,
    this.initialScene,
    this.onSave,
    this.readOnly = false,
  });

  /// Receives the pitch to play in hertz, again whenever it changes, and null
  /// to be silent. Nothing is sent before the learner presses Listen.
  ///
  /// Also called with null from `dispose`, so it must not rebuild an ancestor.
  /// Without it the bench still shows the pitch, but Listen is disabled.
  final void Function(double? hz)? onTone;

  /// A scene from [onSave], read once when the workbench opens.
  ///
  /// Anything that is not a usable bench is refused, including one that needs
  /// an unavailable definition. A new bench opens instead, and [onSave] stays
  /// quiet until the learner chooses to replace the saved copy.
  final String? initialScene;

  /// Receives the whole scene after each committed change by either person.
  final ValueChanged<String>? onSave;

  /// Shows the bench without any way to change, save or listen to it. Turning
  /// this on drops an unfinished gesture and whatever the tutor was preparing.
  final bool readOnly;

  @override
  State<CircuitWorkbench> createState() => _CircuitWorkbenchState();
}

/// What a pointer or the keyboard is holding.
enum _Grip { dial, plug, sketch }

class _CircuitWorkbenchState extends State<CircuitWorkbench> {
  static const _preparation = Duration(milliseconds: 2600);

  late final SceneSession session;
  late final AppLifecycleListener _lifecycle;
  final _mat = GlobalKey(), _plot = GlobalKey();
  final _nodes = <Object, FocusNode>{};
  BenchPlan _plan = BenchPlan.wide;
  int _frame = 0;

  _Grip? _grip;
  Plug? _held;

  /// Whether the held plug was picked up without dragging it along.
  bool _picked = false;
  Offset _start = Offset.zero;
  bool _moved = false;
  double _ohms = 0, _angle = 0;
  List<List<num>> _sweep = const [];

  Proposal? _proposal;
  Timer? _timer;
  String? _notice;

  bool _listening = false;
  double? _playing;

  /// The saved copy could not be opened, so nothing may overwrite it unasked.
  bool _refused = false;

  /// Focus is only outlined for someone who uses the keyboard.
  bool _keyboard = false;

  @override
  void initState() {
    super.initState();
    final saved = widget.initialScene;
    final restored = saved == null ? null : restoreBench(saved);
    session = restored ?? newBench();
    _observe();
    _refused = saved != null && restored == null;
    if (_refused) _notice = widget.readOnly ? refusedLookOnly : refused;
    _lifecycle = AppLifecycleListener(onInactive: _mute, onHide: _mute);
    HardwareKeyboard.instance.addHandler(_sawKey);
  }

  bool _sawKey(KeyEvent _) {
    _keyboard = true;
    return false;
  }

  @override
  void didUpdateWidget(CircuitWorkbench old) {
    super.didUpdateWidget(old);
    if (widget.onTone == null && _listening) {
      // The host lost its sound, so there is nothing left to mute.
      _listening = false;
      _playing = null;
    }
    if (widget.readOnly && !old.readOnly) _suspend();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The lesson keeps the bench mounted while the learner writes. A hidden
    // bench must not keep playing or deliver help they cannot see.
    if (!TickerMode.valuesOf(context).enabled) _suspend();
  }

  void _suspend() {
    _timer?.cancel();
    session.interrupt();
    if (_proposal != null) _notice = stopped;
    _proposal = null;
    _release();
    session.endGesture(cancel: true);
    _listening = false;
    _play();
    _frame++;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    if (_trace) _move?.finish(arguments: {'cancelled': true});
    HardwareKeyboard.instance.removeHandler(_sawKey);
    for (final node in _nodes.values) {
      node.dispose();
    }
    if (_playing != null) widget.onTone?.call(null);
    super.dispose();
  }

  // Changes by the learner.

  /// Brings the sound and the picture up to date with the session.
  void _refresh() {
    _play();
    setState(() => _frame++);
  }

  void _play() {
    if (!session.parts.containsKey('tone')) _listening = false;
    final hz = _listening ? _hertz : null;
    if (hz != _playing) {
      _playing = hz;
      widget.onTone?.call(hz);
    }
  }

  double? get _hertz => session.parts.containsKey('tone')
      ? switch (session.read('tone', 'hertz')) {
          Quantity(:final value) => value.toDouble(),
          _ => null,
        }
      : null;

  bool _begin(_Grip grip) {
    if (widget.readOnly) return false;
    if (_picked) _end(cancel: true);
    if (session.dragging) return false;
    session.beginGesture();
    _grip = grip;
    return true;
  }

  void _end({bool cancel = false}) {
    if (_grip == null) return;
    _release();
    try {
      if (session.endGesture(cancel: cancel) != null) _save();
    } on SceneConflict catch (conflict) {
      _notice = conflict.message;
    }
    _settle();
  }

  void _release() {
    _grip = null;
    _held = null;
    _picked = false;
    _sweep = const [];
  }

  void _apply(Map<String, Part?> patch) {
    if (widget.readOnly) return;
    if (_picked) _end(cancel: true);
    if (session.dragging) return;
    try {
      if (session.edit(patch).touched.isNotEmpty) _save();
    } on SceneConflict catch (conflict) {
      _notice = conflict.message;
    }
    _settle();
  }

  void _settle() {
    if (_proposal?.ready ?? false) _deliver();
    _refresh();
  }

  void _save() {
    _observe();
    final save = widget.onSave;
    if (_refused || save == null) return;
    save(benchCheckpoint(session));
  }

  void _replaceSaved() {
    _refused = false;
    _notice = null;
    _save();
    _refresh();
  }

  Change? get _lastEdit {
    final history = session.history;
    final undone = {for (final change in history) change.undoes};
    for (final change in history.reversed) {
      if (change.author == Author.learner &&
          change.undoes == null &&
          change.touched.isNotEmpty &&
          !undone.contains(change.revision)) {
        return change;
      }
    }
    return null;
  }

  void _undo() {
    if (widget.readOnly) return;
    if (_picked) return _end(cancel: true);
    if (session.dragging) return;
    try {
      while (_lastEdit != null) {
        final change = _lastEdit!;
        session.undo(change);
        // A turn that came back to where it began only left measurements.
        if (!setEquals(change.touched, const {'graph'})) break;
      }
      _save();
    } on SceneConflict {
      _notice = 'Something later builds on that change, so it stays.';
    }
    _settle();
  }

  // The dial.

  Offset _onMat(Offset global) {
    final box = _mat.currentContext!.findRenderObject()! as RenderBox;
    return box.globalToLocal(global) * (_plan.size.width / box.size.width);
  }

  bool _dialDown(Offset at) {
    if (!_begin(_Grip.dial)) return false;
    _node('dial').requestFocus();
    _ohms = session.ohms;
    _angle = (_onMat(at) - _plan.center('dial')).direction;
    return true;
  }

  // Profile the earliest move contributing to each painted frame. This
  // excludes rasterization and display latency. No learner values are logged.
  static const _trace = bool.fromEnvironment('FLAWLEZZ_TRACE_BENCH');
  TimelineTask? _move;
  void _painted() {
    _move?.finish();
    _move = null;
  }

  void _dialMove(Offset at) {
    if (_grip != _Grip.dial) return;
    final arm = _onMat(at) - _plan.center('dial');
    // The angle means nothing right at the center.
    if (arm.distance < 9) return;
    if (_trace && _move == null) {
      final rate = View.of(context).display.refreshRate;
      _move = TimelineTask()
        ..start(
          'Circuit dial to paint',
          arguments: {if (rate > 0) 'frameBudgetUs': (1000000 / rate).round()},
        );
    }
    var turn = arm.direction - _angle;
    if (turn > math.pi) turn -= 2 * math.pi;
    if (turn < -math.pi) turn += 2 * math.pi;
    _angle = arm.direction;
    _ohms = (_ohms + turn / (1.5 * math.pi) * (maxOhms - minOhms)).clamp(
      minOhms,
      maxOhms,
    );
    session.preview({'dial': dialAt(_tenth(_ohms))});
    if (session.read('graph', 'point') case final List<Object> point) {
      _sweep = plotted(_sweep, [point.cast<num>()]);
    }
    _refresh();
  }

  void _dialUp() {
    if (_grip != _Grip.dial) return;
    if (_sweep.isNotEmpty) {
      session.preview({
        'dial': session.parts['dial'],
        'graph': graphOf(number: session.swept + 1, sweep: _sweep),
      });
    }
    _end();
  }

  static double _tenth(double ohms) => (ohms * 10).round() / 10;

  void _turnTo(double ohms) =>
      _apply({'dial': dialAt(_tenth(ohms.clamp(minOhms, maxOhms)))});

  KeyEventResult _dialKey(FocusNode _, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowUp || LogicalKeyboardKey.arrowRight:
        _turnTo(session.ohms + .5);
      case LogicalKeyboardKey.arrowDown || LogicalKeyboardKey.arrowLeft:
        _turnTo(session.ohms - .5);
      case LogicalKeyboardKey.home:
        _turnTo(minOhms);
      case LogicalKeyboardKey.end:
        _turnTo(maxOhms);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  // The wires.

  bool _plugDown(Plug plug, Offset at) {
    // A second press on a picked plug can drag it, or put it back.
    if (_picked && _held == plug) {
      _picked = false;
      _moved = false;
      _start = at;
      _returning = true;
      return true;
    }
    if (!_begin(_Grip.plug)) return false;
    _node(plug).requestFocus();
    _held = plug;
    _start = at;
    _moved = false;
    _returning = false;
    _refresh();
    return true;
  }

  bool _returning = false;

  void _plugMove(Offset at) {
    final held = _held;
    if (_grip != _Grip.plug || held == null) return;
    if (!_moved && (at - _start).distance < 7) return;
    _moved = true;
    final place = _onMat(at);
    _hover(
      held,
      _plan.near(place, except: _otherEnd(held)) ?? _plan.loose(place),
    );
  }

  void _plugUp() {
    if (_grip != _Grip.plug) return;
    if (_moved) return _end();
    if (_returning) return _end(cancel: true);
    _picked = true;
    _refresh();
  }

  Object _otherEnd(Plug plug) =>
      session.end(plug.wire, plug.side == 'from' ? 'to' : 'from');

  /// Shows [plug] at [end] without committing it.
  void _hover(Plug plug, Object end) {
    final wire = session.parts[plug.wire]!;
    session.preview({
      plug.wire: Part(wire.kind, {...wire.inputs, plug.side: end}),
    });
    _refresh();
  }

  void _pick(Plug plug) {
    if (!_begin(_Grip.plug)) return;
    _held = plug;
    _picked = true;
    _refresh();
  }

  void _connect(Object end) {
    _hover(_held!, end);
    _end();
  }

  void _leaveLoose() {
    final held = _held!;
    final at = _plan.plugs(session)[held]!;
    final toward = (_plan.size.center(Offset.zero) - at);
    _connect(_plan.loose(at + toward * .42));
  }

  void _removeWire(String wire) {
    if (widget.readOnly) return;
    if (_picked) _end(cancel: true);
    if (session.dragging) return;
    _apply({
      wire: null,
      'circuit': circuitOf([
        for (final other in session.wires)
          if (other != wire) other,
      ], next: session.nextWire),
    });
    for (final side in const ['from', 'to']) {
      _nodes.remove((wire: wire, side: side))?.dispose();
    }
  }

  void _addWire() {
    if (_picked) _end(cancel: true);
    final number = session.nextWire;
    _apply({
      'wire$number': looseWire(number),
      'circuit': circuitOf([...session.wires, 'wire$number'], next: number + 1),
    });
  }

  KeyEventResult _plugKey(Plug plug, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final press =
        key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.space;
    if (key == LogicalKeyboardKey.delete ||
        key == LogicalKeyboardKey.backspace) {
      _removeWire(plug.wire);
      return KeyEventResult.handled;
    }
    if (!_picked || _held != plug) {
      if (!press || event is KeyRepeatEvent) return KeyEventResult.ignored;
      _pick(plug);
      return KeyEventResult.handled;
    }
    final by = switch (key) {
      LogicalKeyboardKey.arrowRight || LogicalKeyboardKey.arrowDown => 1,
      LogicalKeyboardKey.arrowLeft || LogicalKeyboardKey.arrowUp => -1,
      _ => 0,
    };
    if (by != 0) {
      final free = [
        for (final terminal in terminals)
          if (terminal != _otherEnd(plug)) terminal,
      ];
      final at = free.indexWhere(
        (terminal) => terminal == session.end(plug.wire, plug.side),
      );
      _hover(plug, free[at < 0 ? 0 : (at + by) % free.length]);
      return KeyEventResult.handled;
    }
    if (press) {
      if (event is! KeyRepeatEvent) _end();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  // The sketch.

  void _sketch(Map<int, double> marks) {
    if (_grip != _Grip.sketch) return;
    session.preview({'guess': sketchOf(marks)});
    _refresh();
  }

  // The tutor.

  void _ask(Proposal Function(SceneSession) prepare) {
    if (_proposal != null || widget.readOnly) return;
    final proposal = _proposal = prepare(session);
    _notice = proposal.meanwhile;
    _timer = Timer(_preparation, () {
      proposal.ready = true;
      if (session.dragging) {
        _notice = waiting;
      } else {
        _deliver();
      }
      _refresh();
    });
    _refresh();
  }

  void _deliver() {
    final proposal = _proposal!;
    _proposal = null;
    try {
      session.edit(proposal.patch, ticket: proposal.ticket);
      _notice = null;
      _save();
    } on SceneConflict catch (error) {
      _notice = error.reason == ConflictReason.stale
          ? outdated
          : 'I couldn’t make that change. Your setup is still here.';
    }
  }

  void _interrupt() {
    if (_proposal == null) return;
    _timer?.cancel();
    session.interrupt();
    _proposal = null;
    _notice = stopped;
    _refresh();
  }

  void _mute() {
    _listening = false;
    if (mounted) _refresh();
  }

  void _escape() {
    if (_grip != null) return _end(cancel: true);
    if (_proposal != null) return _interrupt();
    if (_listening) _mute();
  }

  // What is on screen.

  FocusNode _node(Object part) => _nodes.putIfAbsent(
    part,
    () => FocusNode(debugLabel: '$part')
      ..addListener(() {
        if (mounted) setState(() => _frame++);
      }),
  );

  Object? get _focused {
    if (!_keyboard || widget.readOnly) return null;
    for (final MapEntry(key: part, value: node) in _nodes.entries) {
      if (node.hasPrimaryFocus) return part;
    }
    return null;
  }

  /// A nonvisual equivalent of the dial and meter.
  String get _reading => switch (session.amps) {
    Quantity(value: 0) => 'The meter reads 0 A. No current passes through it.',
    Quantity(:final value) when value < 0 =>
      'The meter reads ${ampsText(value)} A. The current enters at its minus side.',
    Quantity(:final value) when value > 4 =>
      'The meter reads ${ampsText(value)} A, past the end of its scale.',
    Quantity(:final value) =>
      'The meter reads ${ampsText(value)} A with the dial at ${session.ohms.toStringAsFixed(1)} Ω.',
    Problem(:final message) => '$message You can still move everything.',
    _ => '',
  };

  static const _names = {
    'battery': 'battery',
    'dial': 'dial',
    'lamp': 'lantern',
    'meter': 'meter',
  };

  static String _terminalName(Ref at) {
    final side = at.part == 'battery' || at.part == 'meter'
        ? (at.name == 'left' ? 'minus' : 'plus')
        : at.name;
    return '${_names[at.part]} $side';
  }

  String _wireName(String wire) =>
      Craft.wires[session.parts[wire]!.inputs['hue']! as int].name;

  @override
  Widget build(BuildContext context) {
    final craft = Craft.of(context);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true): _undo,
        const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): _undo,
        const SingleActivator(LogicalKeyboardKey.escape): _escape,
      },
      child: Listener(
        onPointerDown: (_) => _keyboard = false,
        child: Material(
          color: craft.desk,
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, box) {
                final wide = box.maxWidth >= 860;
                _plan = wide ? BenchPlan.wide : BenchPlan.slim;
                return SingleChildScrollView(
                  child: Center(child: wide ? _roomy(box) : _narrow(box)),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _roomy(BoxConstraints box) {
    final room = math.min(box.maxWidth - 72, 1280.0);
    final byHeight = box.hasBoundedHeight
        ? (box.maxHeight - 260) * BenchPlan.wide.size.aspectRatio
        : double.infinity;
    final mat = math.max(math.min(room * .61, byHeight), 480.0);
    final plot = math.min(room - mat - 30, mat * .74);
    final height = mat / BenchPlan.wide.size.aspectRatio;
    return SizedBox(
      width: mat + 30 + plot,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 20),
          _conversation(roomy: true),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: mat, height: height, child: _bench()),
              const SizedBox(width: 30),
              SizedBox(width: plot, child: _graph(height)),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: mat, child: _tray()),
              const SizedBox(width: 30),
              SizedBox(width: plot, child: _sound()),
            ],
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _narrow(BoxConstraints box) {
    final width = math.min(box.maxWidth - 24, 560.0);
    return SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 12),
          _conversation(roomy: false),
          const SizedBox(height: 12),
          SizedBox(
            height: width / BenchPlan.slim.size.aspectRatio,
            child: _bench(),
          ),
          const SizedBox(height: 10),
          _tray(),
          _sound(),
          const SizedBox(height: 14),
          _graph(math.min(width * 1.12, 470)),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  // Only offer the series-circuit exercise on the wiring it describes.
  // Read committed results here, so drawing or moving a plug cannot shift
  // the work surface underneath the learner.
  static final _series = newBench().read('circuit', 'layout');
  int? _targetOhms;
  int _hintLevel = 0;
  bool _checked = false;
  bool _seriesReady = false;
  String? _observation;

  void _observe() {
    _checked = false;
    _seriesReady =
        session.read('circuit', 'layout') == _series &&
        session.read('battery', 'volts') == const Quantity(6, 'V') &&
        session.read('lamp', 'ohms') == const Quantity(1, 'Ω');
    _observation = null;
    if (!_seriesReady) {
      _targetOhms = null;
      return;
    }
    final run = session.runs.last;
    if (run.length < 2) {
      if (session.marks.isNotEmpty) {
        _observation =
            'Your sketch is in purple. Turn the dial to trace the measurements in red.';
      }
      return;
    }
    final low = run.first, high = run.last;
    if (high.first - low.first < .5) return;
    final guess = session.marks;
    for (final point in run.reversed) {
      final mark = guess[point.first];
      if (mark == null) continue;
      final difference = mark - point.last;
      final comparison = difference.abs() < .06
          ? 'meets the measured curve'
          : 'is ${ampsText(difference.abs())} A ${difference > 0 ? 'above' : 'below'} the reading';
      _observation =
          'At ${point.first.round()} Ω your sketch $comparison. How does it compare at a different setting?';
      return;
    }
    _observation =
        'Across your sweep, the current falls from ${ampsText(low.last)} A to ${ampsText(high.last)} A. What happens if you double the total resistance?';
  }

  void _startTarget() {
    if (session.dragging || _proposal != null) return;
    setState(() {
      _notice = null;
      _targetOhms = session.ohms == 5 ? 3 : 5;
      _hintLevel = 0;
      _checked = false;
    });
  }

  Widget _conversation({required bool roomy}) {
    final remark = session.parts['remark'];
    final about = remark?.inputs['about'] ?? '';
    final earlier =
        _notice == null &&
        about != '' &&
        about != setupOf(session.read('circuit', 'layout'), session.ohms);
    final thinking = _proposal != null;
    final target = widget.readOnly ? null : _targetOhms;
    final matched = target != null && _checked && _checkedOhms == target;
    final goal = target == 3 ? '1.5' : '1';
    final title = matched
        ? 'You set the current to $goal A.'
        : target != null
        ? 'How would you get exactly $goal A?'
        : 'What does the current do as you add resistance?';
    final words =
        _notice ??
        (target != null
            ? switch ((matched, _checked, _hintLevel)) {
                (true, _, _) =>
                  'The lamp adds 1 Ω to your $target Ω setting. Divide 6 V by ${target + 1} Ω and you get $goal A.',
                (_, true, _) =>
                  _checkedOhms < target
                      ? 'The current is still too high. Which way should the resistance change?'
                      : 'The current is too low. Which way should the resistance change?',
                (_, _, 0) =>
                  'Keep the wires in place. Choose a dial setting, then check your reading.',
                (_, _, 1) =>
                  'The current goes through both the dial and the lamp. What resistance do they add up to?',
                _ =>
                  'Divide 6 V by $goal A to find the total resistance. The lamp already contributes 1 Ω.',
              }
            : remark != null
            ? '${earlier ? 'About your earlier setup: ' : ''}${remark.inputs['text']}'
            : widget.readOnly
            ? lookOnly
            : _observation ??
                  'Sketch the curve you expect, then turn the dial to plot the actual current.');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LessonTurn(
          title: title,
          detail: Text(words),
          roomy: roomy,
          resolved: matched,
        ),
        if (!widget.readOnly)
          Padding(
            padding: EdgeInsets.only(left: roomy ? 96 : 50, top: 8),
            child: Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                if (thinking)
                  _Say('Stop', _interrupt, icon: Icons.stop_rounded)
                else if (target != null) ...[
                  if (!matched) ...[
                    _Say('Check reading', () {
                      if (session.dragging) return;
                      setState(() {
                        _checked = true;
                        _checkedOhms = session.ohms;
                      });
                    }),
                    if (_hintLevel < 2)
                      _Say(
                        _hintLevel == 0
                            ? 'Give me a hint'
                            : 'Show the calculation',
                        () => setState(() {
                          _checked = false;
                          _hintLevel++;
                        }),
                      ),
                  ] else
                    _Say('Another target', _startTarget),
                  _Say(
                    'Back to exploring',
                    () => setState(() => _targetOhms = null),
                  ),
                ] else ...[
                  if (_seriesReady && _observation != null && !_refused)
                    _Say(
                      'Try a target',
                      _startTarget,
                      icon: Icons.track_changes_rounded,
                    ),
                  if (!session.parts.containsKey('tone'))
                    _Say('Hear the current', () => _ask(offerSound)),
                  _Say('Give me a hint', () => _ask(readMeter)),
                ],
              ],
            ),
          ),
      ],
    );
  }

  double _checkedOhms = 0;

  /// At least [height] tall, and taller where larger text needs it.
  Widget _graph(double height) => ConstrainedBox(
    constraints: BoxConstraints(minHeight: height),
    child: IntrinsicHeight(child: _sheet()),
  );

  Widget _sheet() {
    final runs = session.runs;
    return PlotSheet(
      key: _plot,
      readOnly: widget.readOnly,
      runs: [...runs.take(runs.length - 1), plotted(runs.last, _sweep)],
      now: switch (session.read('graph', 'point')) {
        final List<Object> point => point.cast<num>(),
        _ => null,
      },
      marks: session.marks,
      onStart: () => _begin(_Grip.sketch),
      onSketch: _sketch,
      onEnd: ({required cancel}) {
        if (_grip == _Grip.sketch) _end(cancel: cancel);
      },
      onEdit: (change) {
        final marks = session.marks;
        change(marks);
        _apply({'guess': sketchOf(marks)});
      },
      onClear: session.marks.isEmpty
          ? null
          : () => _apply({'guess': sketchOf(const {})}),
    );
  }

  Widget _bench() => LayoutBuilder(
    key: _mat,
    builder: (context, box) {
      final unit = box.maxWidth / _plan.size.width;
      final plugs = _plan.plugs(session);
      Positioned spot(Key key, Offset at, double size, Widget child) =>
          Positioned(
            key: key,
            left: at.dx * unit - size / 2,
            top: at.dy * unit - size / 2,
            width: size,
            height: size,
            child: child,
          );
      final dial = math.max(108 * _plan.craft * unit, 48.0);
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Semantics(
              container: true,
              image: true,
              liveRegion: !session.dragging,
              value: _reading,
              label:
                  'Cutting mat with a 6 volt battery, a dial, a 1 ohm paper lantern and a meter',
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: MatPainter(
                    onPainted: _trace ? _painted : null,
                    plan: _plan,
                    craft: Craft.of(context),
                    session: session,
                    revision: _frame,
                    held: _held,
                    focused: _focused,
                    scaler: MediaQuery.textScalerOf(
                      context,
                    ).clamp(maxScaleFactor: 1.25),
                  ),
                ),
              ),
            ),
          ),
          if (session.parts.containsKey('tone')) _horn(unit),
          spot(
            const ValueKey('dial'),
            _plan.center('dial'),
            dial,
            Focus(
              focusNode: _node('dial'),
              canRequestFocus: !widget.readOnly,
              onKeyEvent: _dialKey,
              child: Semantics(
                container: true,
                slider: !widget.readOnly,
                label: 'Resistance dial',
                value: '${session.ohms.toStringAsFixed(1)} ohms',
                increasedValue: widget.readOnly
                    ? null
                    : '${math.min(session.ohms + .5, maxOhms).toStringAsFixed(1)} ohms',
                decreasedValue: widget.readOnly
                    ? null
                    : '${math.max(session.ohms - .5, minOhms).toStringAsFixed(1)} ohms',
                onIncrease: widget.readOnly
                    ? null
                    : () => _turnTo(session.ohms + .5),
                onDecrease: widget.readOnly
                    ? null
                    : () => _turnTo(session.ohms - .5),
                child: widget.readOnly
                    ? const SizedBox.expand()
                    : Grab(
                        cursor: _grip == _Grip.dial
                            ? SystemMouseCursors.grabbing
                            : SystemMouseCursors.grab,
                        onDown: _dialDown,
                        onMove: _dialMove,
                        onUp: _dialUp,
                        onCancel: () {
                          if (_grip == _Grip.dial) _end(cancel: true);
                        },
                        child: const SizedBox.expand(),
                      ),
              ),
            ),
          ),
          for (final MapEntry(key: plug, value: at) in plugs.entries)
            spot(
              ValueKey(plug),
              at,
              math.max(34 * unit, 44),
              _plugHandle(plug),
            ),
          if (_picked)
            for (final terminal in terminals)
              if (terminal != _otherEnd(_held!))
                spot(
                  ValueKey(terminal),
                  _plan.terminal(terminal),
                  48,
                  Semantics(
                    container: true,
                    button: true,
                    label: 'Connect to ${_terminalName(terminal)}',
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _connect(terminal),
                      child: const MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: SizedBox.expand(),
                      ),
                    ),
                  ),
                ),
        ],
      );
    },
  );

  Widget _plugHandle(Plug plug) => Focus(
    focusNode: _node(plug),
    canRequestFocus: !widget.readOnly,
    onKeyEvent: (_, event) => _plugKey(plug, event),
    child: Semantics(
      container: true,
      button: !widget.readOnly,
      selected: _held == plug,
      label:
          '${_wireName(plug.wire)} wire, ${plug.side == 'from' ? 'first' : 'second'} end',
      value: switch (session.end(plug.wire, plug.side)) {
        final Ref at => 'On ${_terminalName(at)}',
        _ => 'Loose on the mat',
      },
      onTap: widget.readOnly
          ? null
          : () => _picked && _held == plug ? _end(cancel: true) : _pick(plug),
      child: widget.readOnly
          ? const SizedBox.expand()
          : Grab(
              onDown: (at) => _plugDown(plug, at),
              onMove: _plugMove,
              onUp: _plugUp,
              onCancel: () {
                if (_grip == _Grip.plug) _end(cancel: true);
              },
              child: const SizedBox.expand(),
            ),
    ),
  );

  Widget _horn(double unit) {
    final scale = unit * (_plan == BenchPlan.wide ? 1.0 : .92);
    final size = HornPainter.size * scale;
    final at = _plan.horn * unit;
    return Positioned(
      left: at.dx - size.width * .42,
      top: at.dy - size.height * .55,
      width: size.width,
      height: size.height,
      child: IgnorePointer(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          curve: Curves.easeOutBack,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 560),
          builder: (context, open, _) => CustomPaint(
            painter: HornPainter(
              craft: Craft.of(context),
              open: open,
              pitch: switch (_hertz) {
                final hz? => ((hz - 220) / 440).clamp(0, 1),
                null => null,
              },
              sounding: _listening,
            ),
          ),
        ),
      ),
    );
  }

  /// The words and tools directly below the mat.
  Widget _tray() {
    final study = Study.of(context);
    final style = TextStyle(
      fontFamily: Study.reading,
      fontSize: 16,
      height: 1.35,
      color: study.ink,
    );
    final held = _picked ? _held : null;
    // The mat already shows the values. Only surface an explanation when
    // there's a problem the instruments cannot show, or a plug needs a target.
    final note = held != null
        ? '${_wireName(held.wire)} wire picked up. Choose a terminal.'
        : switch (session.amps) {
            Problem(:final message) => message,
            Quantity(:final value) when value < 0 =>
              'Current enters the meter’s minus terminal.',
            Quantity(:final value) when value > 4 =>
              'Current exceeds the meter’s scale.',
            _ => null,
          };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (note != null)
          Semantics(liveRegion: true, child: Text(note, style: style)),
        if (widget.readOnly && session.parts.containsKey('remark'))
          Text(lookOnly, style: style),
        if (!widget.readOnly)
          Wrap(
            spacing: 6,
            children: held == null
                ? [
                    if (_lastEdit != null)
                      _Tool('Undo', Icons.undo_rounded, _undo),
                    _Tool(
                      session.wires.length < maxWires
                          ? 'Add a wire'
                          : 'All $maxWires wires used',
                      Icons.add_rounded,
                      session.wires.length < maxWires ? _addWire : null,
                    ),
                    if (_refused && widget.onSave != null)
                      _Tool(
                        'Keep this bench instead',
                        Icons.save_outlined,
                        _replaceSaved,
                      ),
                  ]
                : [
                    _Tool(
                      'Put it back',
                      Icons.undo_rounded,
                      () => _end(cancel: true),
                    ),
                    if (session.end(held.wire, held.side) is Ref)
                      _Tool(
                        'Leave it loose',
                        Icons.link_off_rounded,
                        _leaveLoose,
                      ),
                    _Tool(
                      'Remove wire',
                      Icons.delete_outline_rounded,
                      () => _removeWire(held.wire),
                    ),
                  ],
          ),
      ],
    );
  }

  Widget _sound() {
    if (!session.parts.containsKey('tone')) return const SizedBox.shrink();
    final study = Study.of(context);
    final hz = _hertz;
    final pitch = hz == null
        ? 'Silent'
        : switch (session.read('tone', 'edge')) {
            'above' =>
              '${hz.round()} Hz, as high as it goes. The current is past 4 A.',
            'below' =>
              '${hz.round()} Hz, as low as it goes. The current is below 0 A.',
            _ => '${hz.round()} Hz',
          };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.onTone == null && !widget.readOnly
              ? '$pitch Sound can’t be played here.'
              : pitch,
          style: TextStyle(
            fontFamily: Study.reading,
            fontSize: 16,
            height: 1.35,
            color: study.ink,
          ),
        ),
        const SizedBox(height: 8),
        if (!widget.readOnly)
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: widget.onTone == null
                    ? null
                    : () {
                        _listening = !_listening;
                        _refresh();
                      },
                style: FilledButton.styleFrom(
                  shape: BeveledRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                icon: Icon(
                  _listening
                      ? Icons.volume_off_rounded
                      : Icons.volume_up_rounded,
                ),
                label: Text(_listening ? 'Mute' : 'Listen'),
              ),
              _Tool(
                'Remove sound',
                Icons.close_rounded,
                () => _apply({'tone': null}),
              ),
            ],
          ),
      ],
    );
  }
}

/// Something the learner can say, in the learner's handwriting.
class _Say extends StatelessWidget {
  const _Say(this.words, this.onPressed, {this.icon});
  final String words;
  final VoidCallback onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    return OutlinedButton.icon(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(44, 44),
        foregroundColor: study.ink,
        backgroundColor: study.sheet,
        side: BorderSide(
          color: study.dark ? Craft.plumLight : const Color(0xffb7a3d3),
        ),
        shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(9)),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        textStyle: const TextStyle(
          fontFamily: Study.hand,
          fontSize: 16,
          fontWeight: FontWeight.w500,
        ),
      ),
      icon: icon == null ? null : Icon(icon, size: 20),
      label: Text(words),
    );
  }
}

class _Tool extends StatelessWidget {
  const _Tool(this.label, this.icon, this.onPressed);
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    return TextButton.icon(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: study.accent,
        disabledForegroundColor: study.muted.withValues(alpha: .7),
        minimumSize: const Size(44, 44),
        padding: const EdgeInsets.symmetric(horizontal: 10),
      ),
      icon: Icon(icon, size: 20),
      label: Text(label),
    );
  }
}
