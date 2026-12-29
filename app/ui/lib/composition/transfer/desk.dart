/// The part of the workbench that knows nothing about trains, sentences or
/// networks: who holds the turn, when a tutor action may land, and which help
/// reached the learner.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../engine.dart';

/// [value] when it has type [T], and [otherwise] as the explanation if not.
T need<T>(Object value, String otherwise) =>
    value is T ? value as T : throw Problem(otherwise);

double amount(Object value, String unit) {
  final quantity = need<Quantity>(value, 'This needs a measurement in $unit.');
  if (quantity.unit != unit) {
    throw Problem('This needs $unit and was given ${quantity.unit}.');
  }
  return quantity.value.toDouble();
}

/// Behavior every subject can use. A gauge follows any reading with a unit, or
/// one that answers in words.
final Definitions sharedDefinitions = {
  'words@1': {},
  'gauge@1': {
    'shown': (read) {
      final input = read('input');
      if (input is String) return input;
      final value = need<Quantity>(
        input,
        'A gauge needs something that can be measured.',
      );
      final number = value.unit == 'hops'
          ? '${value.value.round()}'
          : value.value.toStringAsFixed(2);
      return '$number ${value.value == 1 && value.unit == 'hops' ? 'hop' : value.unit}';
    },
  },
};

/// One thing the tutor says, does, or says while doing. It lands whole or not
/// at all. [claims] are the readings its words depend on; [bindings] are parts
/// that only have to be the same part still.
@immutable
class TutorStep {
  const TutorStep({
    this.words,
    this.patch = const {},
    this.claims = const {},
    this.bindings = const {},
  });

  final String? words;
  final Map<String, Part?> patch;
  final Set<Ref> claims;
  final Set<String> bindings;
}

enum TutorState { quiet, preparing, speaking, waiting }

/// Runs one [SceneSession] for a learner and a staged tutor.
class LessonDesk extends ChangeNotifier {
  LessonDesk(Definitions definitions, Map<String, Part> parts)
    : session = SceneSession({...sharedDefinitions, ...definitions}, parts);

  final SceneSession session;

  static const thinking = Duration(milliseconds: 700);

  final _mine = <Change>[];

  /// What each tutor turn changed, so an older turn stays within reach.
  final _help = <List<Change>>[];
  var _helpTurn = 0;
  final _said = <String>[];
  var _steps = <TutorStep>[];
  Ticket? _ticket;
  Timer? _timer;
  var _turn = 0;
  var _due = false;
  var _floorHeld = false;
  String? _asked, _notice;

  /// What the learner last asked, kept beside the reply.
  String? get asked => _asked;

  /// What happened to a reply or an edit, when that needs saying.
  String? get notice => _notice;

  /// True while the learner is thinking aloud. Silence never ends it.
  bool get floorHeld => _floorHeld;
  bool get canUndoMine => _mine.isNotEmpty && !session.dragging;
  bool get canUndoHelp => _help.isNotEmpty && !busy && !session.dragging;
  bool get busy => _steps.isNotEmpty;

  TutorState get state => switch (null) {
    _ when !busy => TutorState.quiet,
    _ when _due => TutorState.waiting,
    _ when _said.isEmpty => TutorState.preparing,
    _ => TutorState.speaking,
  };

  /// The words of this turn that reached the learner and still stand.
  List<String> get said => [
    for (final id in _said)
      if (session.parts[id]?.inputs['text'] case final String text) text,
  ];

  Object read(String part, String name) => session.read(part, name);
  bool has(String part) => session.parts.containsKey(part);

  /// [name] of [part] as a number, or [otherwise] while it has no answer.
  double number(String part, String name, [double otherwise = 0]) =>
      switch (session.read(part, name)) {
        Quantity(:final value) => value.toDouble(),
        _ => otherwise,
      };

  String text(String part, String name) => switch (session.read(part, name)) {
    final String text => text,
    _ => '',
  };

  /// The next unused id of the form `prefix-1`. Numbers of removed parts are
  /// not reused.
  String fresh(String prefix) =>
      '$prefix-${_counts.update(prefix, (n) => n + 1, ifAbsent: () => 1)}';
  final _counts = <String, int>{};

  /// Applies the learner's own edit. Bookkeeping such as a finished trial is
  /// not [undoable] on its own.
  Change? edit(Map<String, Part?> patch, {bool undoable = true}) {
    if (session.dragging) {
      _tell('Finish the change you are making first.');
      return null;
    }
    try {
      final change = session.edit(patch);
      if (undoable && change.touched.isNotEmpty) _mine.add(change);
      _notice = null;
      notifyListeners();
      return change;
    } on SceneConflict catch (conflict) {
      _tell(conflict.message);
      return null;
    }
  }

  void beginGesture() {
    if (session.dragging) return;
    session.beginGesture();
    notifyListeners();
  }

  void preview(Map<String, Part?> patch) {
    if (!session.dragging) return;
    session.preview(patch);
    notifyListeners();
  }

  void endGesture({bool cancel = false}) {
    if (!session.dragging) return;
    try {
      final change = session.endGesture(cancel: cancel);
      if (change != null) {
        _mine.add(change);
        _notice = null;
      }
    } on SceneConflict catch (conflict) {
      _notice = conflict.message;
    }
    _resume();
    notifyListeners();
  }

  void holdFloor() {
    _floorHeld = true;
    notifyListeners();
  }

  void releaseFloor() {
    _floorHeld = false;
    _resume();
    notifyListeners();
  }

  /// A new experiment supersedes the commentary, not any edits it made.
  void returnToWork() {
    _stop();
    _said.clear();
    _notice = null;
    _asked = null;
    notifyListeners();
  }

  /// Starts a tutor turn, replacing any unfinished one. The steps form one
  /// argument: if something a later step relies on changes, the rest is
  /// dropped together with its words.
  void ask(String question, List<TutorStep> steps) {
    _stop();
    _asked = question;
    _notice = null;
    _turn++;
    _said.clear();
    _steps = [...steps];
    if (busy) _schedule(thinking);
    notifyListeners();
  }

  /// Stops the tutor. What already landed stays.
  void interrupt() {
    if (!busy) return;
    _stop();
    _notice = 'Stopped. Nothing else from that reply will arrive.';
    notifyListeners();
  }

  /// Takes back the learner's latest change. A refused undo stays available,
  /// since what stands in its way can be taken back first.
  void undoMine() {
    if (!canUndoMine) return;
    try {
      session.undo(_mine.last);
      _mine.removeLast();
      _notice = null;
    } on SceneConflict {
      _notice = canUndoHelp
          ? 'The tutor’s change builds on that. Undo the tutor’s change first.'
          : 'Something newer builds on that change, so it stays for now.';
    }
    notifyListeners();
  }

  /// Takes back the tutor's latest turn, newest action first, down to anything
  /// the learner has since built on. The rest stays available.
  void undoHelp() {
    if (!canUndoHelp) return;
    final turn = _help.last;
    try {
      while (turn.isNotEmpty) {
        session.undo(turn.last);
        turn.removeLast();
      }
      _help.removeLast();
      _asked = null;
      _notice = 'The tutor’s change is undone. Your work is as you left it.';
    } on SceneConflict {
      _notice =
          'You’ve built on the tutor’s change, so that part stays. Undo your '
          'own later change first to take it back.';
    }
    notifyListeners();
  }

  void _stop() {
    session.interrupt();
    _timer?.cancel();
    _ticket = null;
    _steps = [];
    _due = false;
  }

  /// Guards everything still to come, then waits [delay] before the next step.
  void _schedule(Duration delay) {
    _ticket = session.prepare(
      claims: {
        for (final step in _steps) ...[
          ...step.claims,
          // Rewriting a part relies on everything it held when planned.
          for (final id in step.patch.keys)
            for (final name in session.parts[id]?.inputs.keys ?? <String>[])
              Ref(id, name),
        ],
      },
      bindings: {for (final step in _steps) ...step.bindings},
    );
    _timer = Timer(delay, _deliver);
  }

  void _resume() {
    if (_due) _deliver();
  }

  void _deliver() {
    final step = _steps.first;
    // A requested change may land while someone thinks aloud. Words may not.
    if (session.dragging || (_floorHeld && step.words != null)) {
      _due = true;
      notifyListeners();
      return;
    }
    _due = false;
    final id = 'words-$_turn-${_said.length + 1}';
    try {
      final change = session.edit({
        ...step.patch,
        if (step.words case final words?) id: Part('words@1', {'text': words}),
      }, ticket: _ticket);
      if (_helpTurn != _turn) _help.add([]);
      _helpTurn = _turn;
      _help.last.add(change);
    } on SceneConflict catch (conflict) {
      _stop();
      _notice = conflict.reason == ConflictReason.stale
          ? 'You changed the work while I was replying, so I left the rest '
                'out. Ask again whenever you like.'
          : 'I couldn’t make that change: ${conflict.message}. Your work is as '
                'you left it.';
      notifyListeners();
      return;
    }
    if (step.words != null) _said.add(id);
    _steps.removeAt(0);
    if (busy) {
      _schedule(Duration(milliseconds: 900 + 42 * (step.words?.length ?? 0)));
    }
    notifyListeners();
  }

  void _tell(String message) {
    _notice = message;
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
