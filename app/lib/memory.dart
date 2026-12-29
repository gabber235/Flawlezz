import 'package:learner_ui/memory.dart';
import 'package:material_ui/material_ui.dart';

import 'auth.dart';

/// What the backend keeps about the signed in learner.
class Memory {
  Memory(this._auth);
  final Auth _auth;

  Future<LearnerMemory> load() async {
    final client = Convex(_auth, await _auth.jwt());
    final responses = await Future.wait([
      client.query('notes:list'),
      client.query('profile:get'),
      client.query('ideas:list'),
    ]);
    if (responses case [
      List notes,
      {
        'goal': String? goal,
        'examDate': String? examDate,
        'helpers': bool helpers,
      },
      List ideas,
    ]) {
      return LearnerMemory(
        goal: goal,
        examDate: examDate,
        helpers: helpers,
        notes: [for (final row in notes) _note(row)],
        ideas: [for (final row in ideas) _idea(row)]
          ..sort((a, b) => a.due.compareTo(b.due)),
      );
    }
    throw AuthFailure.unavailable;
  }

  static Note _note(Object? row) => switch (row) {
    {'key': String key, 'text': String text} => (key: key, text: text),
    _ => throw AuthFailure.unavailable,
  };

  static Idea _idea(Object? row) => switch (row) {
    {'name': String name, 'strength': num strength, 'due': num due}
        when due.abs() <= 8640000000000000 =>
      (
        name: name,
        strength: strength.clamp(0, 1).toDouble(),
        due: DateTime.fromMillisecondsSinceEpoch(due.toInt()),
      ),
    _ => throw AuthFailure.unavailable,
  };

  /// Every change sets or deletes a whole value, so one whose response was
  /// lost can be sent again.
  Future<void> apply(MemoryChange change) async {
    final (path, args) = switch (change) {
      SaveNote(:final key, :final text) => (
        'notes:save',
        <String, Object>{'key': key, 'text': text},
      ),
      DeleteNote(:final key) => ('notes:remove', <String, Object>{'key': key}),
      // An empty string clears a field of the profile.
      SetGoal(:final goal) => (
        'profile:set',
        <String, Object>{'goal': goal ?? ''},
      ),
      SetExamDate(:final date) => (
        'profile:set',
        <String, Object>{'examDate': date ?? ''},
      ),
      SetHelpers(:final on) => (
        'profile:setHelpers',
        <String, Object>{'on': on},
      ),
    };
    await Convex(_auth, await _auth.jwt()).mutation(path, args);
  }
}

/// Lets the learner see and change what the tutor remembers. It takes the
/// place of Home, and holds what it loaded only while it is on screen.
class MemoryScreen extends StatefulWidget {
  const MemoryScreen({
    super.key,
    required this.auth,
    required this.onExpired,
    required this.back,
    this.review,
    this.now = DateTime.now,
  });

  final Auth auth;

  /// The session ended and its stored token is already gone. Called at most
  /// once, after the screen dropped what it had loaded.
  final VoidCallback onExpired;
  final VoidCallback back;

  /// Takes a request to review ideas to the tutor, in place of [back].
  final ValueChanged<String>? review;
  final DateTime Function() now;

  @override
  State<MemoryScreen> createState() => _MemoryScreenState();
}

class _MemoryScreenState extends State<MemoryScreen> {
  late final store = Memory(widget.auth);
  LearnerMemory? memory;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final failure = await _attempt(() async {
      final loaded = await store.load();
      if (mounted) setState(() => memory = loaded);
    });
    if (mounted && failure != null) setState(() => error = failure);
  }

  Future<String?> _change(MemoryChange change) => _attempt(() async {
    await store.apply(change);
    if (mounted) setState(() => memory = memory?.after(change));
  });

  /// Returns what to tell the learner when [action] fails.
  Future<String?> _attempt(Future<void> Function() action) async {
    try {
      await action();
      return null;
    } on AuthFailure catch (failure) {
      if (failure == AuthFailure.expired && mounted) {
        setState(() => memory = null);
        widget.onExpired();
      }
      return failure.message;
    } on Exception {
      return AuthFailure.unavailable.message;
    }
  }

  @override
  Widget build(BuildContext context) => MemoryStage(
    memory: memory,
    error: error,
    now: widget.now,
    back: widget.back,
    review: widget.review,
    retry: () {
      setState(() => error = null);
      _load();
    },
    change: _change,
  );
}
