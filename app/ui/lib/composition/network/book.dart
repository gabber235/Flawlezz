import 'dart:convert';

import '../engine.dart';
import 'take.dart';
import 'diagram.dart';
import 'snapshot.dart' show hasWork;

enum NetworkSetup { explore, relay, outage, backup }

/// What this device and the learner's account last had in common: the
/// account's revision, and a mark for the contents of each drawing then.
typedef Agreed = ({int revision, List<String> marks});

/// The drawings of one lesson. A tutor request is applied once, when opened,
/// and only to a new drawing. Reopening the lesson keeps the learner's edits.
class NetworkBook {
  NetworkBook() : takes = [NetworkTake()], labels = ['First route'] {
    _given(const []);
  }
  NetworkBook.sketch() : takes = [NetworkTake.sketch()], labels = ['Sketch'] {
    _given(const []);
  }

  final List<NetworkTake> takes;
  final List<String> labels;
  int index = 0;
  int? _lastTurn;

  /// Null while the account has nothing of this book.
  Agreed? agreed;
  NetworkTake get current => takes[index];

  /// Drawings as the app or the tutor put them there. Until the learner
  /// changes one there is no work in it to keep.
  final _asGiven = Map<NetworkTake, String>.identity();

  void _given(List<NetworkTake> before) {
    for (final take in takes) {
      if (!before.contains(take)) _asGiven[take] = _content(take);
    }
  }

  bool _untouched(NetworkTake take) =>
      !hasWork(take) || _asGiven[take] == _content(take);

  static String _content(NetworkTake take) => jsonEncode(take.fork().save());

  String get finding {
    final t = current;
    if (t.sketch) return '';
    final path = t.route;
    final off = t.devices.values.where((d) => !d.online).map((d) => d.id);
    final disabled = t.cables
        .where((c) => !c.enabled)
        .map((c) => '${c.a}–${c.b}');
    return [
      if (path.isEmpty)
        'No route from ${t.from} to ${t.to}.'
      else
        '${path.join(" → ")} and back in ${t.hops} hops.',
      if (off.isNotEmpty)
        'Powered off: ${off.take(4).join(", ")}${off.length > 4 ? "…" : ""}.',
      if (disabled.isNotEmpty)
        'Disabled cables: ${disabled.take(4).join(", ")}${disabled.length > 4 ? "…" : ""}.',
    ].join(' ');
  }

  void _requireRoom(int count) {
    if (takes.length + count > 32) {
      throw const Problem(
        'All 32 drawings are in use. Open a drawing to keep working.',
      );
    }
  }

  void _append(NetworkTake copy, String name) {
    _requireRoom(1);
    var label = name;
    for (var i = 2; labels.contains(label); i++) {
      label = '$name $i';
    }
    labels.add(label);
    takes.add(copy);
    index = takes.length - 1;
  }

  void duplicate() => _append(current.fork(), 'My copy');
  void newNetwork() => _append(NetworkTake(), 'Network');
  void newSketch() => _append(NetworkTake.sketch(), 'Sketch');

  void _replaceEmptyPage() {
    if (takes.length == 1 &&
        current.sketch &&
        current.session.history.isEmpty &&
        current.ink.isEmpty &&
        current.notes.isEmpty) {
      takes.clear();
      labels.clear();
    }
  }

  /// Materialize a completed tutor turn once. A replay after Undo must not
  /// recreate its drawing or take the learner away from their current work.
  bool illustrate(int turn, TutorDiagram drawing) {
    if (turn <= (_lastTurn ?? -1)) return false;
    final page = NetworkTake.sketch()
      ..illustrate(
        strokes: [
          for (final (a, b) in drawing.lines) [a, b],
        ],
        notes: drawing.labels,
      );
    final before = [...takes];
    _replaceEmptyPage();
    _append(page, drawing.title);
    _given(before);
    _lastTurn = turn;
    return true;
  }

  /// A cold outage needs a working control. If the learner has already
  /// started building, preserve it as well. Never silently power devices on.
  String? prepare(NetworkSetup setup, {int? turn}) {
    final before = [...takes];
    final hint = _prepare(setup, turn);
    _given(before);
    return hint;
  }

  String? _prepare(NetworkSetup setup, int? turn) {
    if (turn != null && turn <= (_lastTurn ?? -1)) {
      if (current.sketch && turn == _lastTurn) {
        final at = takes.lastIndexWhere((t) => !t.sketch);
        if (at < 0) return 'That drawing was removed.';
        index = at;
      }
      return null;
    }
    final source = current;
    if (source.sketch) {
      if (turn == null) return null;
      // Prepare separately so even a multi-drawing request either fits
      // in its entirety or leaves the learner's sketch untouched.
      final next = NetworkBook();
      final hint = next.prepare(setup, turn: turn);
      _replaceEmptyPage();
      _requireRoom(next.takes.length);
      for (final (i, take) in next.takes.indexed) {
        _append(take, next.labels[i]);
      }
      _lastTurn = turn;
      return hint;
    }
    final fresh = takes.length == 1 && source.session.history.isEmpty;
    final copy = fresh ? NetworkTake() : source.fork();
    String? hint;
    switch (setup) {
      case NetworkSetup.explore:
        break;
      case NetworkSetup.relay:
        if (!copy.demonstrate()) {
          throw const Problem(
            'Turn on both ends and a spare server to try a relay.',
          );
        }
        if (fresh) {
          takes[0] = copy;
          labels[0] = 'Via a server';
        } else if (copy.canUndo) {
          _append(copy, copy.hops == 2 ? 'With a shortcut' : 'Via a server');
        }
      case NetworkSetup.outage:
        _requireRoom(!fresh && !copy.canChallenge ? 2 : 1);
        if (!copy.canChallenge) {
          if (!copy.demonstrate()) {
            throw const Problem(
              'Connect the two ends before testing a failure.',
            );
          }
          if (fresh) {
            takes[0] = copy;
            labels[0] = 'Via a server';
          } else {
            _append(copy, copy.hops == 2 ? 'With a shortcut' : 'Via a server');
          }
        }
        final test = current.fork()..breakRoute();
        _append(test, 'Cable failure');
        hint = 'One cable is off. Send a packet and see where it gets.';
      case NetworkSetup.backup:
        if (copy.resilient) {
          hint = 'Every cable already has a detour. Try switching one off.';
        } else {
          if (fresh) {
            takes[0] = NetworkTake()..demonstrate();
            labels[0] = 'Via a server';
            copy.demonstrate();
          }
          if (!copy.addBackup()) {
            throw const Problem('Turn on both ends to try another route.');
          }
          _append(copy, 'Alternate route');
          hint = 'Follow the packet. Which machines does it visit now?';
        }
    }
    if (turn != null) _lastTurn = turn;
    return hint;
  }

  /// What is in each drawing, without how it came about.
  List<String> get contents => [for (final take in takes) _content(take)];

  /// Takes over what changed in [theirs], this book on another device, since
  /// both had [base]: the contents of each drawing then, as [mark] writes
  /// them. A drawing that changed on both sides is kept twice. Throws a
  /// [Problem], and changes nothing, without room for that.
  void absorb(
    NetworkBook theirs, {
    required List<String> base,
    required String Function(String content) mark,
  }) {
    final here = [for (final content in contents) mark(content)];
    final there = [for (final content in theirs.contents) mark(content)];
    final fresh = takes.every(_untouched);
    String? before(int i) => i < base.length ? base[i] : null;
    bool shared(int i) =>
        i < here.length && i < there.length && here[i] == there[i];
    bool gives(int i) => here[i] == before(i) || _untouched(takes[i]);
    // Removed there, and not touched here since.
    bool removed(int i) =>
        i >= there.length && i < base.length && here[i] == base[i];
    // Drawings that stay, by content. Each stands for one of theirs, so a
    // drawing and its duplicate are still two.
    final staying = [
      for (final (i, mark) in here.indexed)
        if (!shared(i) && !removed(i) && !(i < there.length && gives(i))) mark,
    ];
    final replaced = <int>[], added = <int>[];
    for (final (i, mark) in there.indexed) {
      if (shared(i) || mark == before(i) || staying.remove(mark)) continue;
      if (i < here.length && gives(i)) {
        replaced.add(i);
      } else if (hasWork(theirs.takes[i])) {
        added.add(i);
      }
    }
    final gone = [
      for (var i = here.length - 1; i > 0; i--)
        if (removed(i)) i,
    ];
    _requireRoom(added.length - gone.length);
    for (final i in replaced) {
      takes[i] = theirs.takes[i];
      labels[i] = theirs.labels[i];
    }
    final open = current;
    for (final i in gone) {
      takes.removeAt(i);
      labels.removeAt(i);
    }
    for (final i in added) {
      _append(theirs.takes[i], theirs.labels[i]);
    }
    final at = takes.indexOf(open);
    index = fresh
        ? theirs.index.clamp(0, takes.length - 1)
        : at < 0
        ? takes.length - 1
        : at;
    if ((theirs._lastTurn ?? -1) > (_lastTurn ?? -1)) {
      _lastTurn = theirs._lastTurn;
    }
  }

  // Bound retained edits separately from live content. A large live drawing
  // can use the remaining allowance, without retaining its entire history.
  static const maxBytes = 2 * 1024 * 1024;

  /// With [shared] it is written for the account, without what only this
  /// device needs to know.
  String save({int limit = maxBytes, bool shared = false}) {
    final drawings = <Map<String, Object>>[];
    final history = limit ~/ 4 ~/ takes.length;
    var remaining = limit;
    for (final t in takes) {
      Map<String, Object> drawing;
      try {
        drawing = t.save(maxBytes: history);
      } on SceneConflict catch (e) {
        if (e.reason != ConflictReason.tooLarge) rethrow;
        drawing = t.fork().save();
      }
      remaining -= utf8.encode(jsonEncode(drawing)).length;
      if (remaining < 0) {
        throw const SceneConflict(
          'Drawing too large',
          reason: ConflictReason.tooLarge,
        );
      }
      drawings.add(drawing);
    }
    return jsonEncode({
      'version': 1,
      'index': index,
      'turn': _lastTurn,
      'labels': labels,
      'drawings': drawings,
      if (agreed case final agreed? when !shared)
        'agreed': {'revision': agreed.revision, 'marks': agreed.marks},
    });
  }

  factory NetworkBook.restore(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded
        case {
          'version': 1,
          'index': final int index,
          'turn': final int? turn,
          'labels': final List labels,
          'drawings': final List drawings,
        }
        when drawings.length <= 32 &&
            index >= 0 &&
            index < drawings.length &&
            labels.length == drawings.length &&
            labels.every((e) => e is String && e.length <= 60) &&
            drawings.every((e) => e is Map<String, dynamic>)) {
      final book = NetworkBook()
        ..index = index
        .._lastTurn = turn
        ..agreed = switch (decoded['agreed']) {
          {'revision': final int revision, 'marks': final List marks}
              when marks.every((mark) => mark is String) =>
            (revision: revision, marks: marks.cast<String>().toList()),
          _ => null,
        };
      book.takes
        ..clear()
        ..addAll(
          drawings.cast<Map<String, dynamic>>().map(NetworkTake.restore),
        );
      book.labels
        ..clear()
        ..addAll(labels.cast<String>());
      return book;
    }
    throw const SceneConflict('Cannot read this network lesson.');
  }
}
