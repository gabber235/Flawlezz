/// Definitions, one immutable scene state, and coherent reading of that state.
library;

import 'values.dart';

/// Reads an input, a remembered value or another output of the same part.
/// References arrive resolved. Throws [Problem] when the reading is
/// unavailable. Only valid during the call it was passed to.
typedef Read = Object Function(String name);

/// Kind, then output name, then the pure function that computes it.
typedef Definitions = Map<String, Map<String, Object Function(Read)>>;

/// What a kind remembers between observations, and how that advances.
///
/// [step] is pure. It receives the time that passed and returns the remembered
/// values that change. It runs with the real duration when the host clock
/// advances, and with [Duration.zero] when an edit changes something it reads,
/// so a recorder can sample every change. All steps read the same earlier
/// state, which makes feedback between parts well defined.
final class Memory {
  const Memory({required this.initial, required this.step});

  final Map<String, Object> initial;
  final Map<String, Object> Function(Read read, Duration elapsed) step;
}

/// The names a kind provides. A saved scene pins these beside each kind.
typedef Contract = ({List<String> outputs, List<String> memory});

/// The definitions a session can use. A kind can be added, never replaced.
final class Catalog {
  Catalog(
    Definitions definitions,
    Map<String, Memory> memories, {
    this.pins = const {},
  }) {
    add(definitions, memories);
  }

  final _outputs = <String, Map<String, Object Function(Read)>>{};
  final _memories = <String, Memory>{};

  /// Contracts recorded with a saved scene, by kind.
  final Map<String, Contract> pins;

  void add(Definitions definitions, Map<String, Memory> memories) {
    final frozen = <String, Memory>{};
    for (final kind in definitions.keys) {
      if (_outputs.containsKey(kind)) {
        throw SceneConflict(
          '$kind already has a meaning here. Give the new one its own version.',
        );
      }
    }
    for (final MapEntry(key: kind, value: memory) in memories.entries) {
      final outputs = definitions[kind];
      if (outputs == null) throw ArgumentError('$kind has no definition');
      if (memory.initial.keys.any(outputs.containsKey)) {
        throw ArgumentError('$kind computes and remembers the same name');
      }
      frozen[kind] = Memory(
        initial: freeze(memory.initial, refs: false) as Map<String, Object>,
        step: memory.step,
      );
    }
    for (final MapEntry(key: kind, value: outputs) in definitions.entries) {
      _outputs[kind] = Map.unmodifiable(outputs);
    }
    _memories.addAll(frozen);
  }

  /// Whether [kind] is present with the contract the scene was saved with.
  bool has(String kind) {
    if (!_outputs.containsKey(kind)) return false;
    final pin = pins[kind];
    if (pin == null) return true;
    final now = contract(kind);
    return sameValue(pin.outputs, now.outputs) &&
        sameValue(pin.memory, now.memory);
  }

  Contract contract(String kind) => (
    outputs: [...?_outputs[kind]?.keys]..sort(),
    memory: [...?_memories[kind]?.initial.keys]..sort(),
  );

  /// The contract to store for [kind], keeping the pin of an unavailable one.
  Contract pin(String kind) => pins[kind] ?? contract(kind);

  Memory? memory(String kind) => has(kind) ? _memories[kind] : null;

  Map<String, Object Function(Read)> outputs(String kind) =>
      has(kind) ? _outputs[kind]! : const {};

  /// Checks the structure of a part entering the scene and completes its
  /// starting memory. Structure binds every actor, the learner included.
  Part admit(String id, Part part) {
    if (id.isEmpty) throw const SceneConflict('A part needs an identity');
    if (!has(part.kind)) {
      throw SceneConflict('There is no definition for ${part.kind}');
    }
    final outputs = _outputs[part.kind]!;
    final initial = _memories[part.kind]?.initial ?? const <String, Object>{};
    for (final name in part.inputs.keys) {
      if (outputs.containsKey(name) || initial.containsKey(name)) {
        throw SceneConflict('$id.$name is observed, so it cannot be set');
      }
    }
    for (final name in part.memory.keys) {
      if (!initial.containsKey(name)) {
        throw SceneConflict('${part.kind} does not remember "$name"');
      }
    }
    return part.remembering({...initial, ...part.memory});
  }
}

/// The independently changing aspects of a part.
enum Facet { identity, settings, memory }

/// One thing a reading depended on. The part may be absent.
typedef Source = ({String part, Facet facet});

/// The revision at which each facet of a part last changed.
typedef Versions = ({int identity, int settings, int memory});

enum Author { learner, tutor }

/// The change that is responsible for the current settings of a part.
typedef Owner = ({int revision, Author author});

/// A behavior that failed, kept until something it read changes.
typedef Halt = ({Problem problem, Set<Source> sources});

/// One committed or previewed scene. Never mutated once built.
final class SceneState {
  SceneState({
    required Map<String, Part> parts,
    this.versions = const {},
    this.owners = const {},
    this.halts = const {},
    this.revision = 0,
    this.time = Duration.zero,
  }) : parts = Map.unmodifiable(parts);

  final Map<String, Part> parts;

  /// Also holds deleted parts, so a reused name is never mistaken for the
  /// original.
  final Map<String, Versions> versions;
  final Map<String, Owner> owners;
  final Map<String, Halt> halts;
  final int revision;
  final Duration time;

  int version(Source source) {
    final v = versions[source.part];
    if (v == null) return 0;
    return switch (source.facet) {
      Facet.identity => v.identity,
      Facet.settings => v.settings,
      Facet.memory => v.memory,
    };
  }

  /// Applies [patch] as [revision]. Running memory survives a settings edit.
  SceneState edited(
    Map<String, Part?> patch,
    int revision, {
    required Owner? Function(String id) owner,
  }) {
    final parts = {...this.parts};
    final versions = {...this.versions};
    final owners = {...this.owners};
    final changed = <Source>{};
    for (final MapEntry(key: id, value: part) in patch.entries) {
      final old = parts[id];
      final same = old != null && old.kind == part?.kind;
      if (part == null) {
        parts.remove(id);
      } else {
        parts[id] = same ? part.remembering(old.memory) : part;
      }
      final was = versions[id];
      versions[id] = (
        identity: same ? was?.identity ?? 0 : revision,
        settings: revision,
        memory: same ? was?.memory ?? 0 : revision,
      );
      if (owner(id) case final next?) {
        owners[id] = next;
      } else {
        owners.remove(id);
      }
      changed.addAll([
        (part: id, facet: Facet.settings),
        if (!same) (part: id, facet: Facet.identity),
      ]);
    }
    return SceneState(
      parts: parts,
      versions: versions,
      owners: owners,
      halts: {
        for (final e in halts.entries)
          if (parts.containsKey(e.key) &&
              !e.value.sources.any(changed.contains))
            e.key: e.value,
      },
      revision: revision,
      time: time,
    );
  }

  /// Runs every behavior against this state and stores the results as
  /// [revision]. Returns this same object when nothing was remembered.
  ///
  /// With [changed], only behaviors that read one of those sources take part.
  SceneState stepped(
    Catalog catalog,
    Duration elapsed,
    int revision, {
    Set<Source>? changed,
  }) {
    final frame = Frame(catalog, this);
    final parts = {...this.parts};
    final versions = {...this.versions};
    final halts = {...this.halts};
    var moved = false;
    for (final MapEntry(key: id, value: part) in this.parts.entries) {
      final memory = catalog.memory(part.kind);
      if (memory == null || halts.containsKey(id)) continue;
      final (:next, :problem, :sources) = frame._step(id, memory, elapsed);
      if (changed != null && !sources.any(changed.contains)) continue;
      if (problem != null) {
        halts[id] = (
          problem: problem,
          sources: {...sources, (part: id, facet: Facet.settings)},
        );
      } else {
        final updated = part.remembering({...part.memory, ...next});
        if (sameValue(updated.memory, part.memory)) continue;
        parts[id] = updated;
      }
      final was = versions[id];
      versions[id] = (
        identity: was?.identity ?? 0,
        settings: was?.settings ?? 0,
        memory: revision,
      );
      moved = true;
    }
    if (!moved) return this;
    return SceneState(
      parts: parts,
      versions: versions,
      owners: owners,
      halts: halts,
      revision: revision,
      time: time,
    );
  }

  SceneState at(Duration time) => SceneState(
    parts: parts,
    versions: versions,
    owners: owners,
    halts: halts,
    revision: revision,
    time: time,
  );
}

/// A frozen result (possibly a [Problem]) and everything it depended on.
typedef Reading = ({Object value, Set<Source> sources});

/// Reads one state coherently. Each named result is computed once.
///
/// Names are followed one at a time, so a lamp and a solver can use each
/// other's independent outputs. Only a real loop of names is a problem.
final class Frame {
  Frame(this.catalog, this.state);

  final Catalog catalog;
  final SceneState state;
  final _done = <Ref, Reading>{};
  final _active = <Ref, _Computation>{};

  // Keeps a pathological chain from exhausting the stack.
  static const _maxDepth = 1000;

  Reading resolve(Ref ref) {
    final done = _done[ref];
    if (done != null) return done;
    final reentered = _active[ref];
    if (reentered != null) return _loop(ref);
    if (_active.length >= _maxDepth) {
      return (
        value: Problem('Too many readings follow each other', source: ref),
        sources: {for (final c in _active.values) ...c.sources},
      );
    }
    final computation = _active[ref] = _Computation();
    var value = _attempt(ref, computation, () => _compute(ref, computation));
    _active.remove(ref);
    if (computation.looped) {
      value = Problem('$ref depends on itself', source: ref);
    }
    return _done[ref] = (value: value, sources: computation.sources);
  }

  /// Marks every member, so all of them report the loop even if a definition
  /// catches the problem, and whichever of them was read first.
  Reading _loop(Ref ref) {
    final members = _active.entries
        .skipWhile((e) => e.key != ref)
        .map((e) => e.value)
        .toList();
    final sources = {for (final c in members) ...c.sources};
    for (final c in members) {
      c.looped = true;
      c.sources.addAll(sources);
    }
    return (
      value: Problem('$ref depends on itself', source: ref),
      sources: sources,
    );
  }

  /// The names a part offers: inputs, memory and outputs.
  Iterable<Ref> names(String id) {
    final part = state.parts[id];
    if (part == null) return const [];
    return [
      ...part.inputs.keys,
      ...part.memory.keys,
      ...catalog.outputs(part.kind).keys,
    ].map((name) => Ref(id, name));
  }

  /// Every unavailable reading in the scene.
  late final Map<Ref, Problem> problems = {
    for (final id in state.parts.keys)
      for (final ref in names(id))
        if (resolve(ref).value case final Problem problem) ref: problem,
  };

  Object _compute(Ref ref, _Computation c) {
    c.sources.add((part: ref.part, facet: Facet.identity));
    final part = state.parts[ref.part];
    if (part == null) throw Problem('There is no part "${ref.part}"');
    final output = catalog.outputs(part.kind)[ref.name];
    if (output != null) {
      final result = output(_reader(ref.part, c));
      if (result is Problem) throw result;
      return freeze(result, refs: false);
    }
    final remembered = part.memory[ref.name];
    if (remembered != null) {
      c.sources.add((part: ref.part, facet: Facet.memory));
      final halt = state.halts[ref.part];
      if (halt == null) return remembered;
      c.sources.addAll(halt.sources);
      throw halt.problem;
    }
    c.sources.add((part: ref.part, facet: Facet.settings));
    final input = part.inputs[ref.name];
    if (input != null) return _follow(input, c);
    throw Problem(
      catalog.has(part.kind)
          ? '"${ref.part}" has no "${ref.name}"'
          : 'The original ${part.kind} is unavailable',
    );
  }

  ({Map<String, Object> next, Problem? problem, Set<Source> sources}) _step(
    String id,
    Memory memory,
    Duration elapsed,
  ) {
    final c = _Computation()..sources.add((part: id, facet: Facet.identity));
    final result = _attempt(Ref(id, 'memory'), c, () {
      final next = memory.step(_reader(id, c), elapsed);
      for (final name in next.keys) {
        if (!memory.initial.containsKey(name)) {
          throw Problem('"$id" does not remember "$name"');
        }
      }
      return freeze(next, refs: false);
    });
    return switch (result) {
      Problem() => (next: const {}, problem: result, sources: c.sources),
      _ => (
        next: result as Map<String, Object>,
        problem: null,
        sources: c.sources,
      ),
    };
  }

  /// Confines any failure of a definition to the reading it was computing.
  Object _attempt(Ref ref, _Computation c, Object Function() run) {
    try {
      return run();
    } on Problem catch (problem) {
      return problem.from(ref);
    } catch (error) {
      return Problem('$ref could not be worked out', source: ref, cause: error);
    } finally {
      c.finished = true;
    }
  }

  Read _reader(String id, _Computation c) =>
      (name) => _use(Ref(id, name), c);

  Object _use(Ref ref, _Computation c) {
    if (c.finished) throw StateError('Read $ref after its calculation ended');
    final (:value, :sources) = resolve(ref);
    c.sources.addAll(sources);
    if (value is Problem) throw value;
    return value;
  }

  Object _follow(Object input, _Computation c) => switch (input) {
    Ref() => _use(input, c),
    List() => List<Object>.unmodifiable([
      for (final item in input) _follow(item as Object, c),
    ]),
    Map() => Map<String, Object>.unmodifiable({
      for (final e in input.entries)
        e.key as String: _follow(e.value as Object, c),
    }),
    _ => input,
  };
}

final class _Computation {
  final sources = <Source>{};
  bool looped = false;
  bool finished = false;
}
