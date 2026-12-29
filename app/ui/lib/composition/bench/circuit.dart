import 'dart:math' as math;

import '../engine.dart';

/// The two-ended devices on the bench. Each has a left and a right terminal.
const devices = ['battery', 'dial', 'lamp', 'meter'];

/// Every place a plug can go, in the order the arrow keys visit them.
const terminals = [
  Ref('battery', 'left'),
  Ref('battery', 'right'),
  Ref('dial', 'left'),
  Ref('dial', 'right'),
  Ref('lamp', 'right'),
  Ref('lamp', 'left'),
  Ref('meter', 'right'),
  Ref('meter', 'left'),
];

const minOhms = 1.0, maxOhms = 10.0;
const sheetAmps = 6.0;
const maxWires = 8;
const _keptRuns = 4;

const shortCircuit =
    'The battery’s two ends are joined with nothing in between to resist '
    'the current. This model can’t work out a short circuit.';
const bypassed =
    'A wire joins both ends of the meter. This model can’t tell how much '
    'current goes through each of them.';

/// Behavior available to the bench. The session knows none of these subjects.
final Definitions benchDefinitions = {
  'battery@1': {
    ..._ends,
    'link': (read) => _link(read, volts: _in(read('volts'), 'V')),
  },
  'dial@1': {
    ..._ends,
    'resistance': (read) => read('ohms'),
    'link': (read) => _link(read, ohms: _in(read('ohms'), 'Ω')),
  },
  'lamp@1': {
    ..._ends,
    'link': (read) => _link(read, ohms: _in(read('ohms'), 'Ω')),
    'power': (read) {
      final amps = _through(read);
      return Quantity(amps * amps * _in(read('ohms'), 'Ω'), 'W');
    },
  },
  'meter@1': {
    ..._ends,
    'link': _link,
    // The plus side is on the right, as marked on the case.
    'amps': (read) {
      final amps = _through(read);
      return Quantity(amps == 0 ? 0.0 : -amps, 'A');
    },
  },
  'wire@1': {
    // An end lying loose on the bench is attached to nothing.
    'ends': (read) => [
      for (final end in [read('from'), read('to')]) end is String ? end : '',
    ],
  },
  'circuit@1': {
    'currents': (read) => _solve(
      (read('devices') as List).cast<Map<String, Object>>(),
      (read('wires') as List).cast<List<Object>>(),
    ),
    'layout': (read) => ([
      for (final wire in (read('wires') as List).cast<List<Object>>())
        if (!wire.contains('')) ([...wire.cast<String>()]..sort()).join('+'),
    ]..sort()).join(' '),
  },
  // Plots whatever it is given. It has no knowledge of circuits.
  'graph@1': {
    'point': (read) => [
      (read('x') as Quantity).value,
      (read('y') as Quantity).value,
    ],
  },
  'sketch@1': {
    'curve': (read) => [
      for (final mark in (read('marks') as Map<String, Object>).entries)
        [num.parse(mark.key), mark.value],
    ]..sort((a, b) => (a.first as num).compareTo(b.first as num)),
  },
  'pitch@1': {
    'hertz': (read) {
      final low = _in(read('from'), 'Hz'), high = _in(read('to'), 'Hz');
      return Quantity(low + (high - low) * _position(read).clamp(0, 1), 'Hz');
    },
    'edge': (read) => switch (_position(read)) {
      > 1 => 'above',
      < 0 => 'below',
      _ => 'inside',
    },
  },
  'remark@1': {'words': (read) => read('text')},
};

/// The graph remembers what it saw, so undoing a turn of the dial keeps the
/// measurements that were really made.
final Map<String, Memory> benchMemories = {
  'graph@1': Memory(
    initial: const {'runs': <Object>[], 'swept': 0},
    step: (read, _) {
      final series = read('series') as String;
      final runs = [...(read('runs') as List).cast<Map<String, Object>>()];
      // One setting can give different readings once the series changes, so
      // each keeps its own line. Going back to one continues it.
      final at = runs.indexWhere((run) => run['series'] == series);
      var points = at < 0
          ? const <List<num>>[]
          : pointsOf(runs.removeAt(at)['points']!);
      final sweep = read('sweep') as Map<String, Object>;
      final number = sweep['number']! as int;
      final swept = read('swept') as int;
      if (number > swept) points = plotted(points, pointsOf(sweep['points']!));
      try {
        points = plotted(points, [(read('point') as List).cast<num>()]);
      } on Problem {
        // No reading leaves a gap. The earlier measurements still stand.
      }
      runs.add({'series': series, 'points': points});
      return {
        'runs': runs.sublist(math.max(0, runs.length - _keptRuns)),
        'swept': math.max(number, swept),
      };
    },
  ),
};

/// [points] with [more] added in order. A new measurement replaces the old one
/// at the same place.
List<List<num>> plotted(List<List<num>> points, List<List<num>> more) {
  bool replaced(List<num> old) => more.any((p) => (p[0] - old[0]).abs() < .049);
  final latest = <int, List<num>>{
    for (final point in more) (point[0] * 10).round(): point,
  };
  return [
    for (final point in points)
      if (!replaced(point)) point,
    ...latest.values,
  ]..sort((a, b) => a[0].compareTo(b[0]));
}

List<List<num>> pointsOf(Object points) => [
  for (final point in points as List) (point as List).cast<num>(),
];

final Map<String, Object Function(Read)> _ends = {
  'left': (read) => '${read('name')}.left',
  'right': (read) => '${read('name')}.right',
};

/// The number in [value], which has to be measured in [unit].
num _in(Object value, String unit) => switch (value) {
  Quantity(unit: final given, value: final number) when given == unit => number,
  Quantity(unit: final given) => throw Problem(
    'This expects $unit, not $given.',
  ),
  _ => throw Problem('This needs a measurement in $unit.'),
};

Object _link(Read read, {num volts = 0, num ohms = 0}) => {
  'name': read('name'),
  'left': read('left'),
  'right': read('right'),
  'volts': volts,
  'ohms': ohms,
};

num _through(Read read) =>
    (read('circuit') as Map<String, Object>)[read('name')] as num? ??
    (throw const Problem(bypassed));

/// Where the input falls between the ends of the pitch range.
double _position(Read read) {
  final top = read('high') as Quantity;
  if (top.value <= 0) throw const Problem('This sound needs a range.');
  return _in(read('input'), top.unit) / top.value;
}

/// Current through each device from left to right, keyed by its name.
///
/// Kirchhoff's laws are solved together, so any wiring of these devices works.
/// A bypassed meter is left out of the result because its share of the current
/// is undetermined. Everything else on the bench still has an answer.
Map<String, Object> _solve(
  List<Map<String, Object>> parts,
  List<List<Object>> wires,
) {
  final joined = <Object?, Object?>{};
  Object? root(Object? terminal) {
    var at = terminal;
    while (joined[at] != null) {
      at = joined[at];
    }
    return at;
  }

  for (final [from, to] in wires) {
    if (from == '' || to == '') continue;
    final a = root(from), b = root(to);
    if (a != b) joined[a] = b;
  }

  final nodes = <Object?, int>{};
  int node(Object? terminal) =>
      nodes.putIfAbsent(root(terminal), () => nodes.length);
  final currents = <String, Object>{};
  final active = <({String name, int a, int b, num volts, num ohms})>[];
  for (final part in parts) {
    final device = (
      name: part['name']! as String,
      a: node(part['left']),
      b: node(part['right']),
      volts: part['volts']! as num,
      ohms: part['ohms']! as num,
    );
    if (device.a != device.b) {
      active.add(device);
    } else if (device.volts != 0) {
      throw const Problem(shortCircuit);
    } else if (device.ohms != 0) {
      currents[device.name] = 0.0;
    }
  }

  // One node in every separate island is the reference for its voltages.
  final island = List.generate(nodes.length, (i) => i);
  for (final device in active) {
    final old = island[device.a], next = island[device.b];
    for (var i = 0; i < island.length; i++) {
      if (island[i] == old) island[i] = next;
    }
  }
  final sources = [
    for (final device in active)
      if (device.ohms == 0) device,
  ];
  final size = nodes.length + sources.length;
  final rows = List.generate(size, (_) => List.filled(size + 1, 0.0));
  for (final device in active) {
    if (device.ohms == 0) continue;
    final flow = 1 / device.ohms;
    rows[device.a][device.a] += flow;
    rows[device.a][device.b] -= flow;
    rows[device.b][device.b] += flow;
    rows[device.b][device.a] -= flow;
  }
  for (final (i, source) in sources.indexed) {
    final column = nodes.length + i;
    rows[source.a][column] = 1;
    rows[source.b][column] = -1;
    rows[column][source.b] = 1;
    rows[column][source.a] = -1;
    rows[column][size] = source.volts.toDouble();
  }
  for (final reference in {for (final i in island) island.indexOf(i)}) {
    rows[reference].fillRange(0, size + 1, 0);
    rows[reference][reference] = 1;
  }

  final answer = _eliminate(rows);
  if (answer == null) throw const Problem(shortCircuit);
  for (final device in active) {
    final amps = device.ohms == 0
        ? answer[nodes.length + sources.indexOf(device)]
        : (answer[device.a] - answer[device.b]) / device.ohms;
    currents[device.name] = amps.abs() < 1e-9 ? 0.0 : amps;
  }
  return currents;
}

List<double>? _eliminate(List<List<double>> rows) {
  final size = rows.length;
  for (var column = 0; column < size; column++) {
    var pivot = column;
    for (var row = column + 1; row < size; row++) {
      if (rows[row][column].abs() > rows[pivot][column].abs()) pivot = row;
    }
    if (rows[pivot][column].abs() < 1e-9) return null;
    final swap = rows[column];
    rows[column] = rows[pivot];
    rows[pivot] = swap;
    for (var row = 0; row < size; row++) {
      if (row == column) continue;
      final factor = rows[row][column] / rows[column][column];
      if (factor == 0) continue;
      for (var i = column; i <= size; i++) {
        rows[row][i] -= factor * rows[column][i];
      }
    }
  }
  return [for (var i = 0; i < size; i++) rows[i][size] / rows[i][i]];
}

/// The bench a learner first sees. One loop, with nothing measured yet.
Map<String, Part> startingBench() => {
  'battery': Part('battery@1', const {
    'name': 'battery',
    'volts': Quantity(6, 'V'),
  }),
  'dial': Part('dial@1', const {'name': 'dial', 'ohms': Quantity(2, 'Ω')}),
  'lamp': Part('lamp@1', const {
    'name': 'lamp',
    'ohms': Quantity(1, 'Ω'),
    'circuit': Ref('circuit', 'currents'),
  }),
  'meter': Part('meter@1', const {
    'name': 'meter',
    'circuit': Ref('circuit', 'currents'),
  }),
  'wire1': _wire(0, terminals[1], terminals[2]),
  'wire2': _wire(1, terminals[3], terminals[4]),
  'wire3': _wire(2, terminals[5], terminals[6]),
  'wire4': _wire(3, terminals[7], terminals[0]),
  'circuit': circuitOf(['wire1', 'wire2', 'wire3', 'wire4'], next: 5),
  'graph': graphOf(),
  'guess': sketchOf(const {}),
};

Part _wire(int hue, Object from, Object to) =>
    Part('wire@1', {'hue': hue, 'from': from, 'to': to});

/// A new wire lying on the bench with both ends free.
Part looseWire(int number) {
  final drop = .44 + .05 * (number % 4);
  return _wire(
    (number - 1) % maxWires,
    {'x': .52, 'y': drop},
    {'x': .8, 'y': drop + .03},
  );
}

Part dialAt(double ohms) =>
    Part('dial@1', {'name': 'dial', 'ohms': Quantity(ohms, 'Ω')});

Part circuitOf(List<String> wires, {required int next}) => Part('circuit@1', {
  'devices': [for (final name in devices) Ref(name, 'link')],
  'wires': [for (final wire in wires) Ref(wire, 'ends')],
  'next': next,
});

Part graphOf({int number = 0, List<List<num>> sweep = const []}) =>
    Part('graph@1', {
      'x': const Ref('dial', 'resistance'),
      'y': const Ref('meter', 'amps'),
      'series': const Ref('circuit', 'layout'),
      // The path of the latest gesture, which the graph consumes once.
      'sweep': {'number': number, 'points': sweep},
    });

Part sketchOf(Map<int, double> marks) => Part('sketch@1', {
  'marks': {for (final mark in marks.entries) '${mark.key}': mark.value},
});

Part toneOnMeter() => Part('pitch@1', const {
  'input': Ref('meter', 'amps'),
  'high': Quantity(4, 'A'),
  'from': Quantity(220, 'Hz'),
  'to': Quantity(660, 'Hz'),
});

/// Typed access to the parts the workbench puts on screen.
extension BenchView on SceneSession {
  List<String> get wires => [
    for (final ref in parts['circuit']!.inputs['wires']! as List)
      (ref as Ref).part,
  ];
  int get nextWire => (parts['circuit']!.inputs['next']! as num).toInt();
  double get ohms =>
      (parts['dial']!.inputs['ohms']! as Quantity).value.toDouble();
  Object get amps => read('meter', 'amps');

  /// Measurements grouped by wiring, latest last. Each is ohms, amperes.
  List<List<List<num>>> get runs => [
    for (final run in parts['graph']!.memory['runs']! as List)
      pointsOf((run as Map<String, Object>)['points']!),
  ];
  int get swept => parts['graph']!.memory['swept']! as int;
  Map<int, double> get marks => {
    for (final mark
        in (parts['guess']!.inputs['marks']! as Map<String, Object>).entries)
      int.parse(mark.key): (mark.value as num).toDouble(),
  };
  Object end(String wire, String side) => parts[wire]!.inputs[side]!;
}

SceneSession newBench() =>
    SceneSession(benchDefinitions, startingBench(), memories: benchMemories);

/// Bound ordinary uploads well below the server ceiling. When a large live
/// graph alone needs more space, keep it and let the host handle any refusal.
String benchCheckpoint(SceneSession session) {
  for (final budget in const [32768, 65536, 131072, 262144]) {
    try {
      return session.save(maxBytes: budget);
    } on SceneConflict catch (error) {
      if (error.reason != ConflictReason.tooLarge) rethrow;
    }
  }
  return session.save();
}

/// Opens saved work, or returns null if the bench could not show all of it.
SceneSession? restoreBench(String saved) {
  try {
    final session = SceneSession.restore(
      benchDefinitions,
      saved,
      memories: benchMemories,
    );
    return _usable(session) ? session : null;
  } catch (_) {
    // Saved text is untrusted. Any failure here means it is not a bench.
    return null;
  }
}

bool _usable(SceneSession session) {
  if (session.readOnly) return false;
  final parts = session.parts;
  final wires = session.wires;
  final expected = {
    for (final part in startingBench().entries)
      if (part.value.kind != 'wire@1') part.key: part.value.kind,
    for (final wire in wires) wire: 'wire@1',
  };
  const optional = {'tone': 'pitch@1', 'remark': 'remark@1'};
  if (wires.length > maxWires || wires.toSet().length != wires.length) {
    return false;
  }
  if (expected.entries.any((part) => parts[part.key]?.kind != part.value)) {
    return false;
  }
  if (parts.entries.any(
    (part) => (expected[part.key] ?? optional[part.key]) != part.value.kind,
  )) {
    return false;
  }

  bool within(num value, num low, num high) =>
      value.isFinite && value >= low && value <= high;
  bool attached(Object end) => switch (end) {
    Ref(:final part, :final name) =>
      devices.contains(part) && (name == 'left' || name == 'right'),
    {'x': final num x, 'y': final num y} => within(x, 0, 1) && within(y, 0, 1),
    _ => false,
  };
  for (final name in devices) {
    if (parts[name]!.inputs['name'] != name) return false;
    if (session.read(name, 'link') is Problem) return false;
  }
  for (final wire in wires) {
    final hue = parts[wire]!.inputs['hue'];
    if (hue is! int || !within(hue, 0, maxWires - 1)) return false;
    if (!attached(session.end(wire, 'from'))) return false;
    if (!attached(session.end(wire, 'to'))) return false;
    final number = int.tryParse(wire.replaceFirst('wire', ''));
    if (number == null || number >= session.nextWire) return false;
  }
  final tone = parts['tone'];
  if (tone != null) {
    final range = [tone.inputs['from'], tone.inputs['to']];
    // Saved text must never be able to ask for a painful pitch.
    if (range.any((end) => end is! Quantity || !within(end.value, 110, 1320))) {
      return false;
    }
  }
  final remark = parts['remark'];
  if (remark != null) {
    if (remark.inputs['text'] is! String) return false;
    if (remark.inputs['about'] is! String) return false;
  }
  if (session.swept < 0 || session.runs.isEmpty) return false;
  return within(session.ohms, minOhms, maxOhms) &&
      session.marks.entries.every(
        (mark) =>
            within(mark.key, minOhms, maxOhms) &&
            within(mark.value, 0, sheetAmps),
      ) &&
      session.runs.every(
        (run) => run.every(
          (sample) => sample.length == 2 && sample.every((n) => n.isFinite),
        ),
      );
}
