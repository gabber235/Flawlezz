/// One editable scene that the learner and the tutor both change.
///
/// The engine knows parts, readings and changes, and nothing about any
/// subject, drawing, sound or model. It is pure Dart with a single local
/// writer. The host owns the clock, the conversation and delivery timing.
library;

import 'dart:convert';

import 'core/frame.dart';
import 'core/values.dart';

export 'core/frame.dart' show Author, Definitions, Memory, Read;
export 'core/values.dart'
    show ConflictReason, Part, Problem, Quantity, Ref, SceneConflict;

/// What a proposal was based on. Every delivery is checked against it.
///
/// It belongs to one session and one turn, and guards replies by the same
/// tutor too. Prepare one per independently delivered step.
final class Ticket {
  Ticket._(
    this._session,
    this._turn,
    this.revision,
    this._sources,
    this._bindings,
    this._everything,
    this.readings,
  );

  final Object _session;
  final int _turn;
  final int revision;
  final Set<Source> _sources;
  final Set<String> _bindings;
  final bool _everything;

  /// Revisions this ticket delivered itself.
  final _delivered = <int>{};

  /// The committed values of the claims, a [Problem] where unavailable. Send
  /// these to a model rather than reading again, since a drag shows a draft.
  final Map<Ref, Object> readings;
}

/// One attributed edit that was applied as a whole.
final class Change {
  Change._({
    required this.revision,
    required this.author,
    required this.base,
    required this.patch,
    required this.operationId,
    required this.undoes,
    required Map<String, Part?> inverse,
    required Map<String, Owner?> priorOwners,
    required Set<Problem> priorProblems,
  }) : _inverse = inverse,
       _priorOwners = priorOwners,
       _priorProblems = priorProblems;

  /// The revision this change produced.
  final int revision;
  final Author author;

  /// The revision the proposal was based on.
  final int base;

  /// What was asked for. Null removes a part.
  final Map<String, Part?> patch;
  final String? operationId;

  /// The revision of the change this one undid.
  final int? undoes;

  final Map<String, Part?> _inverse;
  final Map<String, Owner?> _priorOwners;
  final Set<Problem> _priorProblems;

  /// The identities that actually changed.
  Set<String> get touched => Set.unmodifiable(_inverse.keys);
}

/// An immutable checkpoint. Reading it never affects the live scene.
final class Moment {
  Moment._(this._catalog, this._state, this.context);

  final Catalog _catalog;
  final SceneState _state;
  late Frame _frame = Frame(_catalog, _state);

  /// What the learner was looking at: viewpoint, target, passage or anchor.
  final Map<String, Object> context;

  int get revision => _state.revision;
  Duration get time => _state.time;
  Map<String, Part> get parts => _state.parts;

  /// The value at this moment, or a [Problem].
  Object read(String part, String name) =>
      _frame.resolve(Ref(part, name)).value;
}

/// The live scene. It owns every write.
///
/// Operations either succeed completely or throw [SceneConflict] and leave
/// the scene as it was.
final class SceneSession {
  /// Starts a scene. [memories] adds remembered state to kinds in
  /// [definitions].
  SceneSession(
    Definitions definitions,
    Map<String, Part> parts, {
    Map<String, Memory> memories = const {},
  }) : _catalog = Catalog(definitions, memories),
       _state = SceneState(parts: const {}) {
    _checkSize(parts.length);
    final admitted = SceneState(
      parts: {
        for (final e in parts.entries) e.key: _catalog.admit(e.key, e.value),
      },
    );
    _state = admitted.stepped(_catalog, Duration.zero, 0);
  }

  SceneSession._(this._catalog, this._state);

  /// Opens a saved scene. Throws [SceneConflict] when [saved] is damaged.
  ///
  /// When a definition is missing, or offers different names than it did, the
  /// scene opens as [readOnly] instead of taking on another meaning. The names
  /// are all that can be checked, so changed behavior needs a new kind.
  factory SceneSession.restore(
    Definitions definitions,
    String saved, {
    Map<String, Memory> memories = const {},
  }) {
    try {
      return _decodeSession(definitions, memories, saved);
    } on FormatException catch (error) {
      throw SceneConflict('This saved scene is damaged: ${error.message}');
    } on TypeError {
      throw const SceneConflict('This saved scene is damaged');
    }
  }

  static const _maxParts = 1000;

  final Catalog _catalog;
  final _identity = Object();
  final _history = <Change>[];
  final _operations = <String, Change>{};
  final _moments = <Moment>[];
  SceneState _state;
  int _turn = 0;

  bool _dragging = false;
  Map<String, Part?> _draftPatch = const {};
  SceneState? _draft;

  Frame? _committedFrame;
  Frame? _draftFrame;

  Frame get _committed => _committedFrame ??= Frame(_catalog, _state);

  /// The parts as shown now, including the draft of a gesture.
  Map<String, Part> get parts => (_draft ?? _state).parts;

  /// Advances with every committed change, remembered state included.
  int get revision => _state.revision;

  /// The logical time that has passed in the scene.
  Duration get time => _state.time;

  bool get dragging => _dragging;

  /// Applied changes, oldest first. After [SceneSession.restore], undo with
  /// the entries found here.
  List<Change> get history => List.unmodifiable(_history);

  List<Moment> get moments => List.unmodifiable(_moments);

  /// Kinds used in the scene whose original definition is unavailable.
  Set<String> get unavailable => {
    for (final part in _state.parts.values)
      if (!_catalog.has(part.kind)) part.kind,
  };

  bool get readOnly => unavailable.isNotEmpty;

  /// Who is responsible for the current settings of [part]. Null for a part
  /// the scene started with.
  Author? authorOf(String part) => _state.owners[part]?.author;

  /// The value as shown now, or a [Problem] that says why there is none.
  Object read(String part, String name) {
    final draft = _draft;
    final frame = draft == null
        ? _committed
        : _draftFrame ??= Frame(_catalog, draft);
    return frame.resolve(Ref(part, name)).value;
  }

  /// Every unavailable reading in the committed scene.
  Map<Ref, Problem> get problems => Map.unmodifiable(_committed.problems);

  /// Adds behavior during the lesson. A kind that exists cannot be redefined.
  void define(
    Definitions definitions, {
    Map<String, Memory> memories = const {},
  }) {
    _catalog.add(definitions, memories);
    _committedFrame = null;
    _draftFrame = null;
    for (final moment in _moments) {
      moment._frame = Frame(_catalog, moment._state);
    }
  }

  /// Captures what a proposal relies on, from the committed scene.
  ///
  /// [claims] are readings whose value the proposal talks about. It goes stale
  /// when anything they depend on changes, even if the value returns.
  /// [bindings] are parts it only connects to, whose value may move freely.
  Ticket prepare({
    Set<Ref> claims = const {},
    Set<String> bindings = const {},
  }) {
    final readings = {for (final ref in claims) ref: _committed.resolve(ref)};
    return Ticket._(
      _identity,
      _turn,
      revision,
      {for (final reading in readings.values) ...reading.sources},
      Set.unmodifiable(bindings),
      false,
      Map.unmodifiable(readings.map((ref, r) => MapEntry(ref, r.value))),
    );
  }

  /// Guards the entire revision. For context that cannot be narrowed, such as
  /// how many parts there are or that something is absent.
  Ticket prepareEverything() =>
      Ticket._(_identity, _turn, revision, const {}, const {}, true, const {});

  /// Ends the turn. Everything prepared during it can no longer be delivered.
  void interrupt() => _turn++;

  /// Applies [patch] as one change. Null removes a part.
  ///
  /// A [ticket] marks the tutor, whose proposal must still hold and may not
  /// break a reading. Without one it is the learner, who may make mistakes.
  /// Repeating an [operationId] returns the original change, also after an
  /// undo, a new turn or a restore.
  Change edit(Map<String, Part?> patch, {Ticket? ticket, String? operationId}) {
    final author = ticket == null ? Author.learner : Author.tutor;
    final earlier = _operations[operationId];
    if (earlier != null) {
      if (earlier.author == author && _samePatch(earlier.patch, patch)) {
        return earlier;
      }
      throw const SceneConflict('This operation was already used elsewhere');
    }
    // A stale proposal is dropped, so say so before asking anyone to wait.
    if (ticket != null) _checkTicket(ticket, patch);
    _checkWritable();
    final change = _commit(
      patch,
      author: author,
      base: ticket?.revision ?? revision,
      operationId: operationId,
      allows: ticket == null ? null : _addsNoProblem,
    );
    if (change.touched.isNotEmpty) ticket?._delivered.add(change.revision);
    return change;
  }

  /// Takes back the settings of [change] and keeps everything else, including
  /// elapsed time and remembered state. Undoing brings back the earlier author
  /// and even an earlier mistake, but never an earlier revision.
  ///
  /// Refused when a touched part was edited since, or when later work would
  /// lose something it reads.
  Change undo(Change change) {
    _checkWritable();
    if (!_history.contains(change)) {
      throw const SceneConflict('That change is not part of this scene');
    }
    if (change.undoes != null) {
      throw const SceneConflict('Make the edit again instead of undoing twice');
    }
    for (final id in change.touched) {
      if (_state.owners[id]?.revision != change.revision) {
        throw SceneConflict(
          '"$id" was changed since',
          reason: ConflictReason.laterWork,
        );
      }
    }
    return _commit(
      change._inverse,
      author: Author.learner,
      base: revision,
      undoing: change,
      allows: (ref, problem) =>
          _addsNoProblem(ref, problem) ||
          change._priorProblems.contains(problem),
      refusal: ConflictReason.laterWork,
    );
  }

  /// Starts holding the scene still for the learner. Edits wait until it ends.
  /// The clock may go on.
  void beginGesture() {
    _checkWritable();
    _dragging = true;
  }

  /// Shows [patch] on top of the committed scene without saving it. Each call
  /// replaces the previous preview.
  void preview(Map<String, Part?> patch) {
    if (!_dragging) {
      throw const SceneConflict('Begin a gesture before previewing');
    }
    final admitted = _admit(patch);
    _show(admitted);
  }

  /// Ends the gesture and commits its last preview as one learner change.
  /// Returns null when it was cancelled or changed nothing.
  Change? endGesture({bool cancel = false}) {
    if (!_dragging) return null;
    final patch = _draftPatch;
    _dragging = false;
    _show(const {});
    if (cancel || _effective(patch).isEmpty) return null;
    return _commit(patch, author: Author.learner, base: revision);
  }

  /// Lets [elapsed] pass for everything that remembers. Settings, their
  /// authors and undo are unaffected. During a gesture the committed settings
  /// apply. A behavior that fails stops alone until something it read changes.
  void advance(Duration elapsed) {
    if (elapsed.isNegative) {
      throw const SceneConflict('Time cannot run backwards');
    }
    if (readOnly) _refuseReadOnly();
    _state = _state.stepped(_catalog, elapsed, revision + 1).at(time + elapsed);
    _committedFrame = null;
    if (_draft != null) _show(_draftPatch);
  }

  /// Keeps the committed scene as a checkpoint that is saved with the lesson.
  Moment remember({Map<String, Object?> context = const {}}) {
    final Map<String, Object> frozen;
    try {
      frozen = freeze(context, refs: true) as Map<String, Object>;
    } on Problem catch (problem) {
      throw SceneConflict('Unusable context: ${problem.message}');
    }
    final moment = Moment._(_catalog, _state, frozen);
    _moments.add(moment);
    return moment;
  }

  /// Goes back to the settings, remembered state and time of [moment], as a
  /// new revision. Ends the turn. Returns today's scene as the way back.
  Moment returnTo(Moment moment) {
    _checkWritable();
    if (!_moments.contains(moment)) {
      throw const SceneConflict('That moment is not part of this scene');
    }
    for (final part in moment.parts.values) {
      if (!_catalog.has(part.kind)) {
        throw SceneConflict(
          'The original ${part.kind} is unavailable',
          reason: ConflictReason.readOnly,
        );
      }
    }
    final today = remember();
    final next = revision + 1;
    final then = moment._state;
    _state = SceneState(
      parts: then.parts,
      versions: {
        for (final id in {
          ..._state.versions.keys,
          ...parts.keys,
          ...then.parts.keys,
        })
          id: (identity: next, settings: next, memory: next),
      },
      owners: then.owners,
      halts: then.halts,
      revision: next,
      time: then.time,
    );
    _committedFrame = null;
    interrupt();
    return today;
  }

  /// The committed scene, its history and its moments as text. A gesture in
  /// progress and outstanding tickets are left out.
  ///
  /// With [maxBytes], the text is at most that many bytes of UTF-8. Only the
  /// ability to undo older changes is given up: the newest unbroken run of
  /// changes that fits is kept, and so is every change with an operation ID,
  /// so a retry can never apply twice. Throws [ConflictReason.tooLarge] when
  /// the rest does not fit. This session itself keeps its whole history.
  String save({int? maxBytes}) => jsonEncode(_encodeSession(this, maxBytes));

  // Checks.

  Never _refuseReadOnly() => throw SceneConflict(
    'This scene can only be read: ${unavailable.join(', ')} is unavailable',
    reason: ConflictReason.readOnly,
  );

  void _checkWritable() {
    if (readOnly) _refuseReadOnly();
    if (_dragging) {
      throw const SceneConflict(
        'The learner is holding the scene',
        reason: ConflictReason.held,
      );
    }
  }

  static void _checkSize(int count) {
    if (count > _maxParts) throw const SceneConflict('Too many parts');
  }

  void _checkTicket(Ticket ticket, Map<String, Part?> patch) {
    Never stale(String why) =>
        throw SceneConflict(why, reason: ConflictReason.stale);

    final base = ticket.revision;
    bool replaced(String id) {
      final version = _state.version((part: id, facet: Facet.identity));
      return version > base && !ticket._delivered.contains(version);
    }

    if (!identical(ticket._session, _identity) || ticket._turn != _turn) {
      stale('The conversation has moved on');
    }
    if (ticket._everything && revision != base) {
      stale('The scene has changed');
    }
    for (final source in ticket._sources) {
      if (_state.version(source) > base) {
        stale('"${source.part}" has changed since it was observed');
      }
    }
    for (final id in ticket._bindings) {
      if (_state.version((part: id, facet: Facet.identity)) > base) {
        stale('"$id" is no longer the same part');
      }
    }
    for (final MapEntry(key: id, value: part) in patch.entries) {
      if (_state.version((part: id, facet: Facet.settings)) > base) {
        stale('"$id" was edited since');
      }
      // Derived here, so a proposal cannot leave out what it connects to.
      for (final ref in part == null ? const <Ref>[] : refsIn(part.inputs)) {
        if (!patch.containsKey(ref.part) && replaced(ref.part)) {
          stale('"${ref.part}" is no longer the same part');
        }
      }
    }
  }

  /// Whether a problem was already there, or a new reading merely inherits it.
  bool _addsNoProblem(Ref ref, Problem problem) {
    final before = _committed;
    if (before.problems[ref] == problem) return true;
    return !before.names(ref.part).contains(ref) &&
        before.problems.values.contains(problem);
  }

  // Writing.

  Map<String, Part?> _admit(Map<String, Part?> patch) {
    final admitted = Map<String, Part?>.unmodifiable({
      for (final MapEntry(key: id, value: part) in patch.entries)
        id: part == null ? null : _catalog.admit(id, part),
    });
    _checkSize(
      {
        ..._state.parts.keys,
        ...patch.keys,
      }.where((id) => !patch.containsKey(id) || patch[id] != null).length,
    );
    return admitted;
  }

  Map<String, Part?> _effective(Map<String, Part?> patch) => {
    for (final MapEntry(key: id, value: part) in patch.entries)
      if (switch ((_state.parts[id], part)) {
        (null, null) => false,
        (final old?, final next?) => !old.sameSettings(next),
        _ => true,
      })
        id: part,
  };

  void _show(Map<String, Part?> patch) {
    _draftPatch = patch;
    _draft = patch.isEmpty
        ? null
        : _state.edited(patch, revision, owner: (id) => _state.owners[id]);
    _draftFrame = null;
  }

  Change _commit(
    Map<String, Part?> patch, {
    required Author author,
    required int base,
    String? operationId,
    Change? undoing,
    bool Function(Ref ref, Problem problem)? allows,
    ConflictReason refusal = ConflictReason.invalid,
  }) {
    final admitted = _admit(patch);
    final effective = _effective(admitted);
    final next = effective.isEmpty ? revision : revision + 1;

    var state = _state;
    if (effective.isNotEmpty) {
      state = _state.edited(
        effective,
        next,
        owner: (id) => undoing == null
            ? (revision: next, author: author)
            : undoing._priorOwners[id],
      );
      state = state.stepped(
        _catalog,
        Duration.zero,
        next,
        changed: {
          for (final id in effective.keys) ...[
            (part: id, facet: Facet.settings),
            if (state.versions[id]!.identity == next)
              (part: id, facet: Facet.identity),
          ],
        },
      );
    }
    final frame = Frame(_catalog, state);
    if (allows != null) {
      for (final MapEntry(key: ref, value: problem) in frame.problems.entries) {
        if (!allows(ref, problem)) {
          throw SceneConflict('$ref: ${problem.message}', reason: refusal);
        }
      }
    }
    final change = Change._(
      revision: next,
      author: author,
      base: base,
      patch: Map.unmodifiable(patch),
      operationId: operationId,
      undoes: undoing?.revision,
      inverse: Map.unmodifiable({
        for (final id in effective.keys) id: _state.parts[id],
      }),
      priorOwners: Map.unmodifiable({
        for (final id in effective.keys) id: _state.owners[id],
      }),
      priorProblems: Set.unmodifiable(_committed.problems.values),
    );
    _state = state;
    _committedFrame = frame;
    _record(change);
    return change;
  }

  void _record(Change change) {
    _history.add(change);
    if (change.operationId case final id?) _operations[id] = change;
  }
}

bool _samePatch(Map<String, Part?> a, Map<String, Part?> b) => sameValue(a, b);

// Storage of a session. Values and parts are encoded in core/values.dart.

const _format = 1;

int _bytes(Object? json) => utf8.encode(jsonEncode(json)).length;

Map<String, Object?> _encodeSession(SceneSession session, int? maxBytes) {
  final kinds = <String>{};
  Object? part(Part? part) {
    if (part == null) return null;
    kinds.add(part.kind);
    return encodePart(part);
  }

  Object patch(Map<String, Part?> patch) => {
    for (final e in patch.entries) e.key: part(e.value),
  };
  Object? owner(Owner? owner) =>
      owner == null ? null : [owner.revision, owner.author.name];
  Object state(SceneState state) => {
    'parts': patch(state.parts),
    'versions': {
      for (final MapEntry(:key, value: v) in state.versions.entries)
        key: [v.identity, v.settings, v.memory],
    },
    'owners': {for (final e in state.owners.entries) e.key: owner(e.value)},
    'halts': {
      for (final MapEntry(:key, value: halt) in state.halts.entries)
        key: {
          'problem': encodeProblem(halt.problem),
          'sources': [
            for (final s in halt.sources) [s.part, s.facet.name],
          ],
        },
    },
    'revision': state.revision,
    'time': state.time.inMicroseconds,
  };

  final scene = state(session._state);
  final moments = [
    for (final moment in session._moments)
      {'state': state(moment._state), 'context': encodeValue(moment.context)},
  ];
  // Pins outlive the changes that used them, so a kind keeps its meaning.
  for (final change in session._history) {
    for (final part in [...change.patch.values, ...change._inverse.values]) {
      if (part != null) kinds.add(part.kind);
    }
  }
  kinds.addAll(session._catalog.pins.keys);

  Object encodeChange(Change change) => {
    'revision': change.revision,
    'author': change.author.name,
    'base': change.base,
    'patch': patch(change.patch),
    'operation': change.operationId,
    'undoes': change.undoes,
    'inverse': patch(change._inverse),
    'owners': {
      for (final e in change._priorOwners.entries) e.key: owner(e.value),
    },
    'problems': [for (final p in change._priorProblems) encodeProblem(p)],
  };
  Map<String, Object?> document(List<Object> history) => {
    'format': _format,
    'definitions': {
      for (final kind in kinds)
        kind: switch (session._catalog.pin(kind)) {
          (:final outputs, :final memory) => [outputs, memory],
        },
    },
    'scene': scene,
    'moments': moments,
    'history': history,
  };

  if (maxBytes == null) {
    return document([for (final c in session._history) encodeChange(c)]);
  }

  // Each change costs its own text and a comma, which overcounts by one.
  var left = maxBytes - _bytes(document(const []));
  final kept = <Change, Object>{};
  for (final change in session._operations.values) {
    final json = kept[change] = encodeChange(change);
    left -= _bytes(json) + 1;
  }
  if (left < 0) {
    throw SceneConflict(
      'The scene and what must stay with it do not fit in $maxBytes bytes',
      reason: ConflictReason.tooLarge,
    );
  }
  for (final change in session._history.reversed) {
    if (kept.containsKey(change)) continue;
    final json = encodeChange(change);
    left -= _bytes(json) + 1;
    if (left < 0) break;
    kept[change] = json;
  }
  return document([for (final change in session._history) ?kept[change]]);
}

SceneSession _decodeSession(
  Definitions definitions,
  Map<String, Memory> memories,
  String saved,
) {
  final data = jsonDecode(saved) as Map<String, dynamic>;
  if (data['format'] != _format) throw const FormatException('Unknown format');

  Map<String, dynamic> map(Object? json) => json as Map<String, dynamic>;
  Map<String, Part?> patch(Object? json) => Map.unmodifiable({
    for (final e in map(json).entries)
      e.key: e.value == null ? null : decodePart(e.value),
  });
  T named<T extends Enum>(List<T> values, Object? name) => values.firstWhere(
    (v) => v.name == name,
    orElse: () => throw FormatException('Unknown name $name'),
  );
  Owner? owner(Object? json) => switch (json) {
    null => null,
    [final int revision, final String author] => (
      revision: revision,
      author: named(Author.values, author),
    ),
    _ => throw const FormatException('Unknown owner'),
  };

  final catalog = Catalog(
    definitions,
    memories,
    pins: {
      for (final MapEntry(key: kind, value: names) in map(
        data['definitions'],
      ).entries)
        kind: switch (names) {
          [final List outputs, final List memory] => (
            outputs: List<String>.from(outputs),
            memory: List<String>.from(memory),
          ),
          _ => throw const FormatException('Unknown definition'),
        },
    },
  );

  SceneState state(Object? json) {
    final data = map(json);
    return SceneState(
      parts: {
        for (final MapEntry(key: id, value: json) in map(data['parts']).entries)
          id: switch (decodePart(json)) {
            final part when catalog.has(part.kind) => catalog.admit(id, part),
            final part => part,
          },
      },
      versions: {
        for (final e in map(data['versions']).entries)
          e.key: switch (e.value) {
            [final int identity, final int settings, final int memory] => (
              identity: identity,
              settings: settings,
              memory: memory,
            ),
            _ => throw const FormatException('Unknown version'),
          },
      },
      owners: {
        for (final e in map(data['owners']).entries) e.key: owner(e.value)!,
      },
      halts: {
        for (final e in map(data['halts']).entries)
          e.key: (
            problem: decodeProblem(map(e.value)['problem']),
            sources: {
              for (final source in map(e.value)['sources'] as List)
                switch (source) {
                  [final String part, final String facet] => (
                    part: part,
                    facet: named(Facet.values, facet),
                  ),
                  _ => throw const FormatException('Unknown source'),
                },
            },
          ),
      },
      revision: data['revision'] as int,
      time: Duration(microseconds: data['time'] as int),
    );
  }

  final session = SceneSession._(catalog, state(data['scene']));
  for (final json in data['moments'] as List) {
    final moment = map(json);
    session._moments.add(
      Moment._(
        catalog,
        state(moment['state']),
        freeze(decodeValue(moment['context']), refs: true)
            as Map<String, Object>,
      ),
    );
  }
  for (final json in data['history'] as List) {
    final change = map(json);
    session._record(
      Change._(
        revision: change['revision'] as int,
        author: named(Author.values, change['author']),
        base: change['base'] as int,
        patch: patch(change['patch']),
        operationId: change['operation'] as String?,
        undoes: change['undoes'] as int?,
        inverse: patch(change['inverse']),
        priorOwners: {
          for (final e in map(change['owners']).entries) e.key: owner(e.value),
        },
        priorProblems: {
          for (final p in change['problems'] as List) decodeProblem(p),
        },
      ),
    );
  }
  _checkHistory(session);
  return session;
}

/// Refuses a restored history whose undo would not return to what was there.
///
/// Older changes may be absent, see [SceneSession.save]. Where both sides of a
/// link are present they must agree. This finds damage, not forgery.
void _checkHistory(SceneSession session) {
  Never damaged(String why) => throw FormatException(why);

  final byRevision = <int, Change>{};
  final operations = <String>{};

  /// [owner] must be the change that gave [id] the settings in [part].
  void checkOwner(String id, Owner? owner, Part? part) {
    final change = byRevision[owner?.revision];
    if (owner == null || change == null) return;
    final given = change.patch[id];
    final matches = given == null || part == null
        ? given == part
        : given.sameSettings(part);
    if (change.undoes != null ||
        change.author != owner.author ||
        !change.touched.contains(id) ||
        !matches) {
      damaged('"$id" does not match the change that made it');
    }
  }

  var last = 0;
  for (final change in session._history) {
    final touched = change.touched;
    final revision = change.revision;
    final applied = touched.isNotEmpty;
    if (revision < last ||
        (applied && revision == last) ||
        revision > session.revision ||
        change.base < 0 ||
        change.base > (applied ? revision - 1 : revision) ||
        (change.undoes ?? 0) > revision) {
      damaged('Changes are out of order');
    }
    if (change.operationId case final id? when !operations.add(id)) {
      damaged('An operation appears twice');
    }
    if (!touched.every(change.patch.containsKey) ||
        touched.length != change._priorOwners.length ||
        !touched.every(change._priorOwners.containsKey)) {
      damaged('A change is incomplete');
    }
    for (final id in touched) {
      final before = change._inverse[id];
      final after = change.patch[id];
      final owner = change._priorOwners[id];
      if (before == null
          ? after == null
          : after?.sameSettings(before) ?? false) {
        damaged('A change has no effect on "$id"');
      }
      if (owner != null && owner.revision >= revision) {
        damaged('Changes are out of order');
      }
      checkOwner(id, owner, before);
    }
    for (final patch in [change.patch, change._inverse]) {
      for (final MapEntry(key: id, value: part) in patch.entries) {
        if (part != null && session._catalog.has(part.kind)) {
          session._catalog.admit(id, part);
        }
      }
    }
    if (applied) byRevision[revision] = change;
    last = revision;
  }

  for (final state in [
    session._state,
    for (final moment in session._moments) moment._state,
  ]) {
    if (state.revision < 0 || state.revision > session.revision) {
      damaged('A moment lies in the future');
    }
    for (final v in state.versions.values) {
      if ([v.identity, v.settings, v.memory].any((r) => r > state.revision)) {
        damaged('A part is newer than its scene');
      }
    }
    for (final MapEntry(key: id, value: owner) in state.owners.entries) {
      if (owner.revision > state.revision) {
        damaged('A part is newer than its scene');
      }
      checkOwner(id, owner, state.parts[id]);
    }
  }
}
