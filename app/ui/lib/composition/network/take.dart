import 'dart:ui';

import '../core/values.dart' show refsIn, sameValue;
import '../engine.dart';
import '../transfer/network_model.dart' show Ends, shortestRoute;
import '../transfer/strokes.dart';

enum Piece {
  laptop('Laptop', 64),
  server('Server', 55),
  database('Database', 44),
  note('Note', 0);

  const Piece(this.label, this.socket);
  final String label;
  final double socket;
}

typedef Device = ({String id, Piece kind, String name, Offset at, bool online});
typedef Cable = ({String id, String a, String b, bool enabled});
typedef DeskNote = ({String id, String text, Offset at, bool label});

final _definitions = <String, Map<String, Object Function(Read)>>{
  'device@1': {'address': (read) => read('online') == true ? read('name') : ''},
  'cable@1': {
    'ends': (read) => read('enabled') == true ? [read('a'), read('b')] : [],
  },
  'sender@1': {
    'path': (read) {
      final links = <Ends>[];
      for (final pair in read('links') as List) {
        if (pair is List && pair.length == 2 && !pair.contains('')) {
          links.add((from: pair.first as String, to: pair.last as String));
        }
      }
      return shortestRoute(
            links,
            read('from') as String,
            read('to') as String,
          ) ??
          <String>[];
    },
  },
  'note@1': {},
  'stroke@1': {},
};

Part _device(Piece kind, String name, Offset at) => Part('device@1', {
  'kind': kind.name,
  'name': name,
  'online': true,
  'at': packPoints([at]),
});

Part _sender(String from, String to, Iterable<String> links) =>
    Part('sender@1', {
      'from': from,
      'to': to,
      'links': [for (final id in links) Ref(id, 'ends')],
    });

/// Each copy starts with the same immutable parts and its own session. Names
/// double as stable addresses, so a deleted machine's name is never recycled.
class NetworkTake {
  NetworkTake.sketch() : this._({});

  bool get sketch => !_parts.containsKey('sender');

  NetworkTake()
    : this._({
        'Laptop': _device(Piece.laptop, 'Laptop', const Offset(-230, 62)),
        'Server': _device(Piece.server, 'Server', const Offset(0, -95)),
        'Database': _device(Piece.database, 'Database', const Offset(230, 62)),
        'sender': _sender('Laptop', 'Database', []),
      });

  NetworkTake._(Map<String, Part> parts)
    : session = SceneSession(_definitions, parts);

  NetworkTake._saved(this.session);

  /// Reopens what [save] returned, including who made each change and what can
  /// be undone. Throws [SceneConflict] when [json] is damaged or from an
  /// unknown version, so the caller can start afresh.
  factory NetworkTake.restore(Map<String, dynamic> json) {
    if (json case {
      'version': _version,
      'scene': final String scene,
      'next': final Map next,
    }) {
      final NetworkTake take;
      try {
        take = NetworkTake._saved(SceneSession.restore(_definitions, scene));
      } on Problem catch (problem) {
        throw SceneConflict('This saved desk is damaged: ${problem.message}');
      }
      for (final MapEntry(:key, :value) in next.entries) {
        if (key is! String || value is! int || value < 1) {
          throw const SceneConflict('This saved desk has unknown names');
        }
        take._next[key] = value;
      }
      if (take.sketch != (json['sketch'] == true)) {
        throw const SceneConflict('Missing drawing content');
      }
      return take
        .._checkRestored()
        .._restoreUndo();
    }
    throw const SceneConflict('This is not a saved desk');
  }

  static const _version = 1;

  /// The whole desk as JSON data, for storage on this device.
  Map<String, Object> save({int? maxBytes}) => {
    'version': _version,
    if (sketch) 'sketch': true,
    'scene': session.save(maxBytes: maxBytes),
    'next': {..._next},
  };

  /// Undo always takes back the latest edit, so the history alone determines
  /// what is left to undo.
  void _restoreUndo() {
    final history = session.history;
    for (final change in history) {
      if (change.undoes == null) {
        _undo.add(change);
      } else if (_undo.isEmpty && change.undoes! < history.first.revision) {
        // The inverse is already reflected in the live drawing. Its original
        // edit fell outside the retained history, so neither is undoable.
        continue;
      } else if (_undo.isEmpty ||
          _undo.removeLast().revision != change.undoes) {
        throw const SceneConflict('This saved desk has a damaged history');
      }
    }
  }

  /// The scene checks its own structure. This checks that it is a network.
  void _checkRestored() {
    Never damaged(String id) =>
        throw SceneConflict('This saved desk is damaged at "$id"');

    if (session.readOnly) {
      throw const SceneConflict(
        'This saved desk needs a newer version',
        reason: ConflictReason.readOnly,
      );
    }
    final past = [
      for (final change in session.history) ...change.patch.entries,
    ];
    for (final MapEntry(key: id, value: part) in [..._parts.entries, ...past]) {
      if (part != null && !_wellFormed(id, part)) damaged(id);
      // A counter that lags behind would overwrite this part later on.
      final name = RegExp(r'^(ink-|note-|[A-Z][a-z]+ )(\d+)$').firstMatch(id);
      if (name != null &&
          (int.tryParse(name[2]!) ?? double.infinity) >=
              (_next[name[1]] ?? 0)) {
        damaged(id);
      }
    }
    if (sketch) {
      for (final part in [..._parts.values, ...past.map((e) => e.value)]) {
        if (part != null && part.kind != 'note@1' && part.kind != 'stroke@1') {
          damaged('sender');
        }
      }
      return;
    }
    final machines = _ids('device@1').toSet();
    if (!machines.containsAll([from, to])) damaged('sender');
    for (final cable in cables) {
      if (!machines.containsAll([cable.a, cable.b])) damaged(cable.id);
    }
    final links = refsIn(_parts['sender']!.inputs['links']!);
    if (!sameValue(
      [for (final ref in links) ref.part]..sort(),
      _ids('cable@1').toList()..sort(),
    )) {
      damaged('sender');
    }
    if (session.problems.keys.firstOrNull case final ref?) damaged(ref.part);
  }

  static bool _wellFormed(String id, Part part) {
    bool points(Object? value, {int? count}) =>
        value is List &&
        value.isNotEmpty &&
        value.length.isEven &&
        (count == null || value.length == count * 2) &&
        value.every((n) => n is num);
    return switch ((part.kind, part.inputs)) {
      (
        'device@1',
        {
          'kind': final String kind,
          'name': final String name,
          'online': bool(),
          'at': final at,
        },
      ) =>
        name == id &&
            kind != Piece.note.name &&
            Piece.values.any((piece) => piece.name == kind) &&
            points(at, count: 1),
      (
        'cable@1',
        {
          'a': Ref(part: final a, name: 'address'),
          'b': Ref(part: final b, name: 'address'),
          'enabled': bool(),
        },
      ) =>
        a != b && id == _cableId(a, b),
      (
        'sender@1',
        {
          'from': final String a,
          'to': final String b,
          'links': final List links,
        },
      ) =>
        id == 'sender' &&
            a != b &&
            links.every((link) => link is Ref && link.name == 'ends'),
      ('note@1', {'at': final at, 'text': String()}) => points(at, count: 1),
      ('stroke@1', {'points': final ink}) => points(ink),
      _ => false,
    };
  }

  final SceneSession session;
  final _undo = <Change>[];
  Map<String, Part> get _parts => session.parts;
  bool get canUndo => _undo.isNotEmpty;
  String get from => session.read('sender', 'from') as String;
  String get to => session.read('sender', 'to') as String;
  List<String> get route => sketch
      ? const []
      : (session.read('sender', 'path') as List).cast<String>();
  int get hops => route.isEmpty ? 0 : (route.length - 1) * 2;
  String get result {
    if (!sketch) return hops == 0 ? 'No route' : '$hops hops round trip';
    if (notes.isEmpty) return ink.isEmpty ? 'Blank page' : 'Sketch';
    return notes.length == 1 ? '1 note' : '${notes.length} notes';
  }

  // The scene revision restarts on a fork. Keep the next identities
  // separately so neither a fork nor an undo can reuse an existing mark.
  final _next = <String, int>{};
  String _fresh(String prefix, [int first = 1]) {
    final n = _next[prefix] ?? first;
    _next[prefix] = n + 1;
    return '$prefix$n';
  }

  NetworkTake fork() => NetworkTake._(_parts).._next.addAll(_next);

  Iterable<String> _ids(String kind) =>
      _parts.keys.where((id) => _parts[id]!.kind == kind);
  Offset _at(String id) => unpackPoints(_parts[id]!.inputs['at']).single;
  Map<String, Device> get devices => {
    for (final id in _ids('device@1'))
      id: (
        id: id,
        kind: Piece.values.byName(_parts[id]!.inputs['kind'] as String),
        name: id,
        at: _at(id),
        online: _parts[id]!.inputs['online'] == true,
      ),
  };
  List<DeskNote> get notes => [
    for (final id in _ids('note@1'))
      (
        id: id,
        at: _at(id),
        text: _parts[id]!.inputs['text'] as String,
        label: _parts[id]!.inputs['label'] == true,
      ),
  ];
  Map<String, List<Offset>> get ink => {
    for (final id in _ids('stroke@1'))
      id: unpackPoints(_parts[id]!.inputs['points']),
  };
  List<Cable> get cables => [
    for (final id in _ids('cable@1'))
      (
        id: id,
        a: (_parts[id]!.inputs['a'] as Ref).part,
        b: (_parts[id]!.inputs['b'] as Ref).part,
        enabled: _parts[id]!.inputs['enabled'] == true,
      ),
  ];

  void _edit(Map<String, Part?> patch, {bool tutor = false}) {
    if (patch.isEmpty) return;
    if (patch.values.any((part) => part?.kind == 'cable@1') ||
        patch.keys.any((id) => _parts[id]?.kind == 'cable@1')) {
      final links = _ids('cable@1').toSet();
      for (final entry in patch.entries) {
        if (entry.value == null) links.remove(entry.key);
        if (entry.value?.kind == 'cable@1') links.add(entry.key);
      }
      patch['sender'] = _sender(from, to, links);
    }
    if (_parts.length +
            patch.keys.where((id) => !_parts.containsKey(id)).length >
        1000) {
      throw const Problem('This desk is full. Erase something to make room.');
    }
    _undo.add(
      session.edit(patch, ticket: tutor ? session.prepareEverything() : null),
    );
  }

  void undo() {
    if (canUndo) session.undo(_undo.removeLast());
  }

  void _set(String id, String field, Object value) {
    final part = _parts[id]!;
    _edit({
      id: Part(part.kind, {...part.inputs, field: value}),
    });
  }

  void move(String id, Offset at) => _set(id, 'at', packPoints([at]));
  void power(String id) => _set(id, 'online', !devices[id]!.online);
  void toggle(Cable line) => _set(line.id, 'enabled', !line.enabled);
  void remove(String id) {
    if (!sketch && (id == from || id == to)) return;
    _edit({
      id: null,
      for (final line in cables)
        if (line.a == id || line.b == id) line.id: null,
    });
  }

  void endpoints(String a, String b) {
    if (a == b || (a == from && b == to)) return;
    _edit({'sender': _sender(a, b, _ids('cable@1'))});
  }

  String draw(List<Offset> points) {
    final id = _fresh('ink-');
    _edit({
      id: Part('stroke@1', {'points': packPoints(points)}),
    });
    return id;
  }

  /// A worked sketch uses ordinary editable marks. One undo removes the
  /// tutor's whole contribution, regardless of how many strokes it took.
  void illustrate({
    required List<List<Offset>> strokes,
    required Map<Offset, String> notes,
  }) {
    _edit({
      for (final points in strokes)
        _fresh('ink-'): Part('stroke@1', {'points': packPoints(points)}),
      for (final entry in notes.entries)
        _fresh('note-'): Part('note@1', {
          'at': packPoints([entry.key]),
          'text': entry.value,
          'label': true,
        }),
    }, tutor: true);
  }

  void note(Offset at, String text, {String? id}) {
    _edit({
      id ?? _fresh('note-'): Part('note@1', {
        'at': packPoints([at]),
        'text': text,
        if (id != null && _parts[id]?.inputs['label'] == true) 'label': true,
      }),
    });
  }

  void add(Piece kind, Offset at, {String? replace}) {
    assert(kind != Piece.note);
    final name = _fresh('${kind.label} ', 2);
    _edit({?replace: null, name: _device(kind, name, at)});
  }

  /// One cable joins a pair of machines, whichever end was picked up first.
  static String _cableId(String a, String b) =>
      a.compareTo(b) < 0 ? '$a~$b' : '$b~$a';

  void _wire(Map<String, Part?> patch, String a, String b) {
    final id = _cableId(a, b);
    if (a == b || _parts[id]?.inputs['enabled'] == true) return;
    patch[id] = Part('cable@1', {
      'a': Ref(a, 'address'),
      'b': Ref(b, 'address'),
      'enabled': true,
    });
  }

  void connect(String a, String b) {
    final patch = <String, Part?>{};
    _wire(patch, a, b);
    _edit(patch);
  }

  /// One undo removes only the demonstration, including any reactivated
  /// cables. A shortcut the learner added still wins on the next send.
  bool demonstrate() {
    final all = devices;
    final relay = all.values
        .where(
          (d) =>
              d.kind == Piece.server && d.online && d.id != from && d.id != to,
        )
        .firstOrNull;
    if (relay == null || !all[from]!.online || !all[to]!.online) return false;
    final patch = <String, Part?>{};
    _wire(patch, from, relay.id);
    _wire(patch, relay.id, to);
    _edit(patch, tutor: true);
    return true;
  }

  // Resilience. Every finding is worked out from the live cables, so it can
  // never outlast the network it describes.

  /// The machines from sender to target over the cables [usable] admits.
  List<String> _pathOver(bool Function(Cable) usable) =>
      shortestRoute(
        [
          for (final line in cables)
            if (usable(line)) (from: line.a, to: line.b),
        ],
        from,
        to,
      ) ??
      const [];

  /// Whether there is a working route to put to the test.
  bool get canChallenge => route.isNotEmpty;

  /// The first cable on the current route that no other route can replace.
  /// Null when there is none, and also when nothing gets through at all.
  String? get vulnerableCable {
    final all = devices, path = route;
    for (var i = 1; i < path.length; i++) {
      final id = _cableId(path[i - 1], path[i]);
      final detour = _pathOver(
        (line) =>
            line.id != id &&
            line.enabled &&
            all[line.a]!.online &&
            all[line.b]!.online,
      );
      if (detour.isEmpty) return id;
    }
    return null;
  }

  /// Whether a packet still gets through after losing any single cable. Losing
  /// a machine is a different test, which this does not answer.
  bool get resilient => canChallenge && vulnerableCable == null;

  /// The tutor unplugs one cable on the current route. It picks one without a
  /// detour if there is any, so a weakness shows. Returns the cable, or null
  /// when there is no route to test.
  String? breakRoute() {
    if (!canChallenge) return null;
    final path = route;
    final id = vulnerableCable ?? _cableId(path[0], path[1]);
    final part = _parts[id]!;
    _edit({
      id: Part(part.kind, {...part.inputs, 'enabled': false}),
    }, tutor: true);
    return id;
  }

  /// The tutor adds a second way through that shares no cable or relay with
  /// the current route, or with the broken one when nothing gets through. It
  /// uses a spare server if there is one and otherwise brings a new one.
  ///
  /// A broken cable stays broken, so a repaired route has only this way through
  /// and is not yet [resilient]. Returns false, changing nothing, when the
  /// network is resilient already or either end is switched off.
  bool addBackup() {
    final all = devices;
    if (resilient || !all[from]!.online || !all[to]!.online) return false;
    final original = canChallenge
        ? route
        : _pathOver((line) => all[line.a]!.online && all[line.b]!.online);
    final broken = {
      for (final line in cables)
        if (!line.enabled) line.id,
    };
    final spare = all.values
        .where(
          (d) =>
              d.kind == Piece.server &&
              d.online &&
              d.id != from &&
              d.id != to &&
              !original.contains(d.id) &&
              !broken.contains(_cableId(from, d.id)) &&
              !broken.contains(_cableId(d.id, to)),
        )
        .firstOrNull;
    final patch = <String, Part?>{};
    final relay = spare?.id ?? _fresh('${Piece.server.label} ', 2);
    if (spare == null) {
      patch[relay] = _device(Piece.server, relay, _roomForRelay());
    }
    _wire(patch, from, relay);
    _wire(patch, relay, to);
    _edit(patch, tutor: true);
    return true;
  }

  /// A clear place near the middle of the two ends, below them if possible.
  Offset _roomForRelay() {
    final all = devices;
    final taken = [
      for (final d in all.values) d.at,
      for (final note in notes) note.at,
    ];
    final middle = (all[from]!.at + all[to]!.at) / 2;
    // The desk holds finitely many things, so some row further out is free.
    for (var row = 64.0; ; row += 86) {
      for (final x in const [0.0, 190.0, -190.0]) {
        for (final y in [row, -row]) {
          final at = middle + Offset(x, y);
          if (taken.every(
            (p) => (p.dx - at.dx).abs() >= 180 || (p.dy - at.dy).abs() >= 134,
          )) {
            return at;
          }
        }
      }
    }
  }
}

String closingLine(List<NetworkTake> takes) {
  if (takes.any((t) => t.sketch)) {
    return takes.length == 1
        ? 'Your work so far'
        : 'Your work in ${takes.length} drawings';
  }
  final a = takes.first, b = takes.last;
  if (a.from == b.from && a.to == b.to) {
    if (takes.length > 1 && a.canChallenge && !b.canChallenge) {
      return 'The first route works. Where does the last one break?';
    }
    if (b.canChallenge &&
        takes.length > 2 &&
        takes
            .skip(1)
            .any((t) => t.from == b.from && t.to == b.to && !t.canChallenge)) {
      return 'The packet gets through again in ${b.hops} hops.';
    }
    if (a.hops > 0 && b.hops > 0 && a.hops != b.hops) {
      return 'The round trip went from ${a.hops} hops to ${b.hops}.';
    }
    if (a.hops == 0 && b.hops > 0) {
      return 'You opened a route from ${b.from} to ${b.to}.';
    }
  }
  if (takes.length > 1) return 'Your network in ${takes.length} drawings';
  return b.hops == 0
      ? 'Your network so far'
      : '${b.from} to ${b.to} and back in ${b.hops} hops.';
}
