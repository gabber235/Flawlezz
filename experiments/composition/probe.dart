// Executable design probe, not production code. Trusted Dart functions, small
// JSON fixtures and a single local writer. No generated code or device effects.
import 'dart:convert';
import 'dart:math' as math;

typedef Data = Map<String, Object?>;
typedef Scene = Map<String, Data>;
typedef Patch = Map<String, Data?>;
typedef Read = Object Function(String);
typedef Output = Object Function(Read);
typedef Quantity = ({double value, String unit});
typedef Problem = ({String reason});
typedef Change = ({
  int rev,
  String actor,
  Patch inverse,
  Map<String, int> priorOwners,
  Map<String, Problem> priorProblems,
});
typedef Ticket = ({
  int turn,
  int base,
  Set<String> assumptions,
  Set<String> bindings,
});

Never reject(String why) => throw FormatException(why);

Object? freeze(Object? v) => switch (v) {
  Map m => Map<String, Object?>.unmodifiable(
    m.map((k, v) => MapEntry(k as String, freeze(v))),
  ),
  List l => List<Object?>.unmodifiable(l.map(freeze)),
  _ => v,
};
Scene decode(String source) =>
    (freeze(jsonDecode(source)) as Map).cast<String, Data>();
Quantity q(num n, String unit) {
  if (!n.isFinite) reject('nonfinite');
  return (value: n.toDouble(), unit: unit);
}

double amount(Object x, String unit) {
  if (x is! Quantity || x.unit != unit) reject('expected $unit');
  return x.value;
}

// One output may depend on another output of the same instance. A physical
// network belongs to one solver. Here we only model parallel ideal resistors.
final definitions = <String, Map<String, Output>>{
  'load@1': {
    'resistance': (get) => get('setting'),
    'power': (get) => q(
      math.pow(amount(get('current'), 'A'), 2) *
          amount(get('resistance'), 'ohm'),
      'W',
    ),
  },
  'parallel@1': {
    'amps': (get) {
      final voltage = amount(get('voltage'), 'V');
      final branches = get('branches');
      if (branches is! List) reject('expected branches');
      var amps = 0.0;
      for (final branch in branches) {
        final ohms = amount(branch as Object, 'ohm');
        if (ohms <= 0) reject('This ideal circuit needs positive resistance.');
        amps += voltage / ohms;
      }
      return q(amps, 'A');
    },
  },
  'pendulum@1': {
    'speed': (get) => q(math.sqrt(2 * 9.81 * amount(get('drop'), 'm')), 'm/s'),
  },
  'pitch@1': {
    'hz': (get) {
      final high = get('high');
      if (high is! Quantity || high.value <= 0) reject('positive scale needed');
      final fraction = amount(get('input'), high.unit) / high.value;
      return q(220 + 440 * fraction.clamp(0, 1), 'Hz');
    },
  },
  'passage@1': {
    'words': (get) {
      final text = get('text');
      if (text is! String) reject('expected text');
      return text.split(' ');
    },
  },
  'value@1': {},
};

// Only inputs explicitly supplied to a definition can be read. The host resolves
// all references, including aliases, through the same memoized observation.
class Frame {
  Frame(this.scene);
  final Scene scene;
  final _memo = <String, Object>{};
  final _busy = <String>{};
  final observed = <String>{};

  Object _input(Object? v) => switch (v) {
    {'ref': String path} => read(path),
    {'unit': String unit, 'value': num n} => q(n, unit),
    List items => List<Object>.unmodifiable(items.map(_input)),
    String s => s,
    _ => reject('bad input'),
  };

  Object read(String path) {
    if (_memo.containsKey(path)) return _memo[path]!;
    if (!_busy.add(path)) reject('cycle');
    try {
      final keys = path.split('.');
      if (keys.length != 2 || keys.contains('')) reject('bad reference');
      final [id, name] = keys;
      observed.add(id);
      final part = scene[id] ?? reject('missing input');
      final outputs = definitions[part['kind']] ?? reject('missing definition');
      final fn = outputs[name];
      if (fn != null && part.containsKey(name)) reject('two writers');
      final result = fn == null
          ? _input(part[name])
          : fn((field) => read('$id.$field'));
      return _memo[path] = freeze(result)!;
    } finally {
      _busy.remove(path);
    }
  }

  Map<String, Object> sample() {
    final values = <String, Object>{};
    for (final entry in scene.entries) {
      final part = entry.value;
      final outputs = definitions[part['kind']] ?? reject('missing definition');
      for (final name in {...part.keys, ...outputs.keys}..remove('kind')) {
        final path = '${entry.key}.$name';
        try {
          values[path] = read(path);
        } on FormatException catch (e) {
          values[path] = (reason: e.message);
        }
      }
    }
    return values;
  }
}

// In this small model settings and advancing memory occupy different records.
// A binding cares about identity, a factual claim about all sources read.
class Session {
  Session(Scene initial) : saved = jsonEncode(initial) {
    Frame(decode(saved)).sample();
  }
  String saved;
  final history = <Change>[];
  final changed = <String, int>{};
  final replaced = <String, int>{};
  final owner = <String, int>{};
  int turn = 0;
  bool dragging = false;
  // Use one fresh reader for all observations included in a tutor request.
  Ticket prepare(Set<String> paths, {Set<String> bindings = const {}}) {
    final snapshot = frame;
    for (final path in paths) {
      snapshot.read(path);
    }
    return (
      turn: turn,
      base: history.length,
      assumptions: Set.unmodifiable(snapshot.observed),
      bindings: Set.unmodifiable(bindings),
    );
  }

  Frame get frame => Frame(decode(saved));

  Map<String, Object> preview(Scene patch) {
    if (!dragging) reject('no gesture');
    return Frame(decode(jsonEncode({...decode(saved), ...patch}))).sample();
  }

  Change edit(String actor, Patch patch, {Ticket? ticket, Change? reversing}) {
    if (dragging) reject('held');
    if (actor == 'tutor' && ticket == null) reject('ticket required');
    if (ticket != null &&
        (ticket.turn != turn ||
            ticket.bindings.any((id) => (replaced[id] ?? 0) > ticket.base) ||
            {
              ...patch.keys,
              ...ticket.assumptions,
            }.any((id) => (changed[id] ?? 0) > ticket.base))) {
      reject('stale');
    }
    final before = decode(saved);
    final next = {...before};
    for (final e in patch.entries) {
      if (e.value == null) {
        next.remove(e.key);
      } else {
        next[e.key] = e.value!;
      }
    }
    final encoded = jsonEncode(next);
    final newValues = Frame(decode(encoded)).sample();
    // Undo may restore a previous problem, but never orphan a new reader.
    final oldValues = Frame(before).sample();
    final previous = <String, Problem>{
      for (final e in oldValues.entries)
        if (e.value is Problem) e.key: e.value as Problem,
    };
    if (actor != 'learner') {
      for (final e in newValues.entries) {
        if (e.value is Problem &&
            previous[e.key] != e.value &&
            reversing?.priorProblems[e.key] != e.value) {
          reject((e.value as Problem).reason);
        }
      }
    }
    final rev = history.length + 1;
    final inverse = Map<String, Data?>.unmodifiable({
      for (final id in patch.keys) id: before[id],
    });
    final Change change = (
      rev: rev,
      actor: actor,
      inverse: inverse,
      priorOwners: Map.unmodifiable({
        for (final id in patch.keys) id: owner[id] ?? 0,
      }),
      priorProblems: Map.unmodifiable(previous),
    );
    history.add(change);
    for (final id in patch.keys) {
      if (before[id]?['kind'] != next[id]?['kind']) replaced[id] = rev;
      changed[id] = rev;
      owner[id] = reversing?.priorOwners[id] ?? rev;
    }
    saved = encoded;
    return change;
  }

  void undo(Change change) {
    if (change.inverse.keys.any((id) => owner[id] != change.rev)) {
      reject('later edit');
    }
    edit('undo', change.inverse, reversing: change);
  }
}

Data ref(String path) => {'ref': path};
Data literal(num value, String unit) => {'value': value, 'unit': unit};
Data knob(num ohms) => {'kind': 'value@1', 'r': literal(ohms, 'ohm')};
Data board(List<Object> branches) => {
  'kind': 'parallel@1',
  'voltage': literal(12, 'V'),
  'branches': branches,
};
Data tone(String source, String unit) => {
  'kind': 'pitch@1',
  'high': literal(4, unit),
  'input': ref(source),
};
Data sentence(String text) => {'kind': 'passage@1', 'text': text};

void check(bool ok, String name) {
  if (!ok) throw StateError(name);
  print('PASS  $name');
}

void fails(String why, void Function() run) {
  try {
    run();
  } on FormatException catch (error) {
    if (error.message == why) return;
    rethrow;
  }
  throw StateError('Expected rejection for $why');
}

void main() {
  final demo = Session({
    'knob': knob(12),
    'meter': board([ref('knob.r')]),
  });
  final link = demo.prepare({}, bindings: {'meter'});
  final atOne = demo.prepare({'meter.amps'});
  final first = demo.edit('learner', {'knob': knob(6)});
  fails(
    'stale',
    () => demo.edit('tutor', {'hint': sentence('One amp')}, ticket: atOne),
  );
  demo.edit('tutor', {'tone': tone('meter.amps', 'A')}, ticket: link);
  check(
    demo.frame.read('tone.hz') == q(440, 'Hz'),
    'live binding follows changed reading while old claim is dropped',
  );
  final second = demo.edit('learner', {'knob': knob(3)});
  demo.undo(second);
  demo.undo(first);
  fails(
    'stale',
    () => demo.edit('tutor', {'hint': sentence('One amp')}, ticket: atOne),
  );
  check(
    demo.frame.read('tone.hz') == q(330, 'Hz'),
    'two undos restore authorship without reviving old claims',
  );
  final oldMeter = demo.prepare({}, bindings: {'meter'});
  demo.edit('learner', {'meter': null});
  demo.edit('learner', {'meter': board([])});
  fails(
    'stale',
    () =>
        demo.edit('tutor', {'copy': tone('meter.amps', 'A')}, ticket: oldMeter),
  );
  check(
    demo.frame.read('meter.amps') == q(0, 'A'),
    'binding refuses replacement under same name',
  );

  final queue = Session({
    'rate': {'kind': 'value@1', 'speed': literal(2, 'items/s')},
  });
  final rate = queue.edit('learner', {
    'rate': {'kind': 'value@1', 'speed': literal(5, 'items/s')},
  });
  final seenRate = queue.prepare({'rate.speed'});
  queue.edit('clock', {
    'stock': {'kind': 'value@1', 'waiting': literal(15, 'items')},
  });
  queue.edit('tutor', {'hint': sentence('Five per second')}, ticket: seenRate);
  queue.undo(rate);
  check(
    queue.frame.read('rate.speed') == q(2, 'items/s') &&
        queue.frame.read('stock.waiting') == q(15, 'items'),
    'elapsed work neither invalidates a rate claim nor rewinds on rate undo',
  );

  final s = Session({
    'knob': knob(12),
    'load': {
      'kind': 'load@1',
      'setting': ref('knob.r'),
      'current': ref('meter.amps'),
    },
    'meter': board([ref('load.resistance')]),
    'note': sentence('It will double.'),
  });
  final prepared = s.prepare({'meter.amps'});
  s.edit('learner', {'note': sentence('I predict double.')});
  final sound = s.edit('tutor', {
    'tone': tone('meter.amps', 'A'),
  }, ticket: prepared);
  final trial = s.saved;
  check(
    s.frame.read('load.power') == q(12, 'W') &&
        s.frame.read('tone.hz') == q(330, 'Hz'),
    'late sound survives unrelated edit, named reads avoid false cycle',
  );
  final oldHint = s.prepare({'meter.amps'});
  s.dragging = true;
  final live = s.preview({'knob': knob(6)});
  fails('held', () => s.undo(sound));
  check(
    live['tone.hz'] == q(440, 'Hz') &&
        live['load.power'] == q(24, 'W') &&
        s.saved == trial,
    'coherent preview, no writes or undo during gesture',
  );
  s.dragging = false;
  final drag = s.edit('learner', {'knob': knob(6)});
  fails(
    'stale',
    () => s.edit('tutor', {'hint': sentence('One amp')}, ticket: oldHint),
  );
  s.undo(drag);
  fails(
    'stale',
    () => s.edit('tutor', {'hint': sentence('One amp')}, ticket: oldHint),
  );
  check(s.saved == trial, 'undo does not revive stale statements');
  s.edit('learner', {'knob': knob(6)});
  final dependent = s.edit('learner', {
    'plot': {'kind': 'value@1', 'sample': ref('tone.hz')},
  });
  fails('missing input', () => s.undo(sound));
  check(
    s.frame.read('plot.sample') == q(440, 'Hz'),
    'undo cannot orphan a learner addition',
  );
  s.undo(dependent);
  s.undo(sound);
  check(
    s.frame.read('meter.amps') == q(2, 'A') &&
        !decode(s.saved).containsKey('tone') &&
        Frame(decode(trial)).read('meter.amps') == q(1, 'A'),
    'selective undo preserves newer work and historical trial',
  );
  final ticket = s.prepare({});
  final prompt = s.edit('tutor', {
    'example': sentence('He run'),
  }, ticket: ticket);
  fails(
    'stale',
    () => s.edit('tutor', {'example': sentence('Old reply')}, ticket: ticket),
  );
  s.edit('learner', {'example': sentence('He runs')});
  fails('later edit', () => s.undo(prompt));
  final observed = s.frame;
  final words = observed.read('example.words') as List;
  try {
    words.clear();
    throw StateError('mutable');
  } on UnsupportedError {}
  check(
    (observed.read('example.words') as List).last == 'runs',
    'learner correction survives stale tutor, creation undo and output mutation',
  );
  final interrupted = s.prepare({});
  s.turn++;
  fails(
    'stale',
    () => s.edit('tutor', {'brake': knob(5)}, ticket: interrupted),
  );
  final before = s.saved;
  void propose(Patch patch) => s.edit('tutor', patch, ticket: s.prepare({}));
  fails('expected V', () => propose({'tone': tone('meter.amps', 'V')}));
  fails('bad reference', () => propose({'tone': tone('meter', 'A')}));
  fails(
    'missing definition',
    () => propose({
      'new': {'kind': 'unknown@1'},
    }),
  );
  fails(
    'two writers',
    () => propose({
      'meter': {...board([]), 'amps': literal(12, 'A')},
    }),
  );
  fails(
    'cycle',
    () => propose({
      'knob': {'kind': 'value@1', 'r': ref('knob.r')},
    }),
  );
  fails(
    'missing input',
    () => propose({'knob': null, 'extra': sentence('Oops')}),
  );
  check(
    s.saved == before,
    'interrupt and invalid tutor batches have no partial effect',
  );
  s.edit('learner', {'knob': knob(0)});
  final broken = s.frame.sample();
  check(
    broken['meter.amps'] is Problem &&
        broken['example.words'] is List &&
        s.frame.read('knob.r') == q(0, 'ohm'),
    'unsupported learner setup remains editable with local diagnostic',
  );
  propose({
    'meter': {
      ...board([ref('load.resistance')]),
      'label': 'Your meter',
    },
  });
  final repair = s.edit('learner', {'knob': knob(6)});
  s.undo(repair);
  check(
    s.frame.sample()['meter.amps'] is Problem &&
        s.frame.read('meter.label') == 'Your meter',
    'annotate an existing problem and undo a fix back to the original mistake',
  );
  s.edit('learner', {'meter': board([]), 'load': null});
  check(s.frame.read('meter.amps') == q(0, 'A'), 'open circuit');
  s.edit('learner', {
    'meter': board([literal(12, 'ohm'), literal(6, 'ohm')]),
  });
  check(s.frame.read('meter.amps') == q(3, 'A'), 'new parallel branches');
  final swing = Session({
    'swing': {'kind': 'pendulum@1', 'drop': literal(2 / 9.81, 'm')},
    'tone': tone('swing.speed', 'm/s'),
  });
  check(
    swing.frame.read('tone.hz') == q(440, 'Hz'),
    'same mapping for speed, explicit scale',
  );
  final chain = Session({
    'n0': knob(10),
    for (int i = 1; i <= 200; i++)
      'n$i': {'kind': 'value@1', 'r': ref('n${i - 1}.r')},
  });
  check(chain.frame.read('n200.r') == q(10, 'ohm'), '200 acyclic aliases');
}
