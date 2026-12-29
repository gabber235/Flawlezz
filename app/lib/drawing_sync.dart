import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:learner_ui/composition/engine.dart';
import 'package:learner_ui/composition/network/book.dart';
import 'package:learner_ui/composition/network/snapshot.dart';

import 'lessons.dart';

/// Keeps the drawings of one lesson the same on every device of the learner.
///
/// The device comes first: a drawing is kept there before it is sent, and
/// everything here may fail without the learner noticing. What could not be
/// sent goes along with the next change, or when the lesson opens again.
class DrawingSync {
  DrawingSync(this._lessons, this._threadId, this._storage, this._key);

  /// After the last stroke, so a burst of them is sent once.
  static const pause = Duration(seconds: 2);

  /// Under what the server accepts. Older undo steps are left out first.
  static const limit = 880000;

  static const _patience = Duration(seconds: 15);

  final Lessons _lessons;
  final String _threadId;
  final FlutterSecureStorage _storage;
  final String _key;

  /// What this device and the server last had in common.
  ({int revision, List<String> marks}) _base = (revision: 0, marks: const []);
  late final Future<void> _ready = _restore();

  NetworkBook? _latest;
  Timer? _timer;
  Future<void>? _sending;

  /// Another device saved first, so [pull] has something new.
  void Function()? onBehind;

  static String mark(String content) =>
      sha256.convert(utf8.encode(content)).toString();
  static List<String> _marks(NetworkBook book) => [
    for (final content in book.contents) mark(content),
  ];

  static ({int revision, List<String> marks})? _read(String raw) =>
      switch (jsonDecode(raw)) {
        {'revision': final int revision, 'marks': final List marks} => (
          revision: revision,
          marks: marks.cast<String>().toList(),
        ),
        _ => null,
      };

  /// Whether the account has everything in [drawings], as this device kept
  /// them, going by what it kept in [agreed] about the last time they met.
  static bool safe(String drawings, String? agreed) {
    try {
      final base = agreed == null ? null : _read(agreed);
      final book = NetworkBook.restore(drawings);
      return !book.takes.any(hasWork) ||
          base != null && _same(_marks(book), base.marks);
    } on Exception {
      return false;
    }
  }

  Future<void> _restore() async {
    try {
      final raw = await _storage.read(key: _key).timeout(_patience);
      if (raw == null) return;
      _base = _read(raw) ?? _base;
    } on Exception {
      // Without it, a drawing that differs is kept twice rather than lost.
    }
  }

  Future<void> _agree(int revision, List<String> marks) async {
    _base = (revision: revision, marks: marks);
    try {
      await _storage
          .write(
            key: _key,
            value: jsonEncode({'revision': revision, 'marks': marks}),
          )
          .timeout(_patience);
    } on Exception {
      // As above.
    }
  }

  /// Newer work of another device, to give to [merge]. Null when there is
  /// none or when it can't be reached or read.
  Future<({int revision, NetworkBook book})?> pull() async {
    await _ready;
    try {
      final saved = await _lessons.loadDrawings(_threadId).timeout(_patience);
      if (saved == null || saved.revision == _base.revision) return null;
      return (revision: saved.revision, book: NetworkBook.restore(saved.book));
    } on Exception {
      return null;
    }
  }

  /// Brings [theirs] into [book]. False when there is no room for both.
  bool merge(NetworkBook book, ({int revision, NetworkBook book}) theirs) {
    // Read before the merge: undo in a drawing of theirs that is taken over
    // changes it here.
    final marks = _marks(theirs.book);
    try {
      book.absorb(theirs.book, base: _base.marks, mark: mark);
    } on Problem {
      return false;
    }
    unawaited(_agree(theirs.revision, marks));
    changed(book);
    return true;
  }

  /// Sends [book] once the learner pauses.
  void changed(NetworkBook book) {
    _latest = book;
    _timer?.cancel();
    _timer = Timer(pause, () => unawaited(flush()));
  }

  /// Sends the last change now.
  Future<void> flush() {
    _timer?.cancel();
    return _sending ??= _send().whenComplete(() => _sending = null);
  }

  Future<void> _send() async {
    await _ready;
    while (_latest != null) {
      final book = _latest!;
      _latest = null;
      final marks = _marks(book);
      if (_same(marks, _base.marks)) continue;
      // An empty page is no work to take along.
      if (_base.revision == 0 && !book.takes.any(hasWork)) continue;
      try {
        final receipt = await _lessons
            .saveDrawings(
              _threadId,
              expectedRevision: _base.revision,
              book: book.save(limit: limit),
            )
            .timeout(_patience);
        if (receipt.conflict) {
          onBehind?.call();
          return;
        }
        await _agree(receipt.revision, marks);
      } on Exception {
        return;
      }
    }
  }

  static bool _same(List<String> a, List<String> b) =>
      a.length == b.length &&
      [for (final (i, mark) in a.indexed) b[i] == mark].every((same) => same);
}
