import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:learner_ui/composition/engine.dart';
import 'package:learner_ui/composition/network/book.dart';
import 'package:learner_ui/composition/network/snapshot.dart';

import 'auth.dart';
import 'lessons.dart';

/// Keeps the drawings of one lesson the same on every device of the learner.
///
/// The device comes first: a drawing is kept there before it is sent, and
/// everything here may fail without the learner noticing. What could not be
/// sent is tried again, also when the lesson opens again.
///
/// What this device and the account last had in common is in the book itself
/// ([NetworkBook.agreed]), so the two are always kept in one write. Apart,
/// an old drawing could pass for a new change and replace the account's.
class DrawingSync {
  DrawingSync(this._lessons, this._threadId, this._agree);

  /// After the last stroke, so a burst of them is sent once.
  static const pause = Duration(seconds: 2);

  /// Under what the server accepts. Older undo steps are left out first.
  static const limit = 880000;

  static const _patience = Duration(seconds: 15);

  final Lessons _lessons;
  final String _threadId;

  /// Notes on this device that the account has what is kept here, for when
  /// the lesson closes before its next change.
  final Future<void> Function(Agreed agreed) _agree;

  NetworkBook? _latest;
  Timer? _timer, _again;
  Future<void>? _sending;
  int _failures = 0;
  bool _behind = false, _closed = false;

  /// The account has something new, so [pull] is worth a try.
  void Function()? onBehind;

  /// Whether the drawing is too large for the account.
  bool get tooLarge => _tooLarge;
  bool _tooLarge = false;
  void Function()? onTooLarge;

  static String mark(String content) =>
      sha256.convert(utf8.encode(content)).toString();
  static List<String> marks(NetworkBook book) => [
    for (final content in book.contents) mark(content),
  ];

  /// Whether the account has everything in a book as this device kept it.
  static bool safe(String kept) {
    try {
      final book = NetworkBook.restore(kept);
      return _empty(book) || _known(book, marks(book));
    } on Exception {
      return false;
    }
  }

  /// An empty page is no work to take along. One the account has drawings
  /// for is: the learner erased them.
  static bool _empty(NetworkBook book) =>
      book.agreed == null && !book.takes.any(hasWork);

  static bool _known(NetworkBook book, List<String> marks) =>
      switch (book.agreed) {
        final agreed? => same(marks, agreed.marks),
        null => false,
      };

  /// Newer work of another device than [book] knows, to give to [merge].
  /// Null when there is none or when it can't be reached or read.
  Future<({int revision, NetworkBook book})?> pull(NetworkBook book) async {
    final SavedDrawings? saved;
    try {
      saved = await _lessons.loadDrawings(_threadId).timeout(_patience);
    } on Exception {
      if (_behind) _later(() => onBehind?.call());
      return null;
    }
    _behind = false;
    if (saved == null || !_newer(saved.revision, book)) return null;
    try {
      return (revision: saved.revision, book: NetworkBook.restore(saved.book));
    } on Exception {
      return null;
    }
  }

  /// An answer that took long may be older than what was sent since.
  static bool _newer(int revision, NetworkBook book) =>
      revision > (book.agreed?.revision ?? 0);

  /// Brings [theirs] into [book], which then has to be kept on this device.
  /// False when there is no room for both.
  bool merge(NetworkBook book, ({int revision, NetworkBook book}) theirs) {
    if (!_newer(theirs.revision, book)) return true;
    // Read before the merge: undo in a drawing of theirs that is taken over
    // changes it here.
    final agreed = (revision: theirs.revision, marks: marks(theirs.book));
    try {
      book.absorb(
        theirs.book,
        base: book.agreed?.marks ?? const [],
        mark: mark,
      );
    } on Problem {
      return false;
    }
    book.agreed = agreed;
    return true;
  }

  /// Sends [book], which this device has kept, once the learner pauses.
  void changed(NetworkBook book) {
    _latest = book;
    if (_closed) return;
    _again?.cancel();
    _timer?.cancel();
    _timer = Timer(pause, () => unawaited(flush()));
  }

  /// Sends the last change now, also one that failed before.
  Future<void> flush() {
    _again?.cancel();
    _timer?.cancel();
    return _sending ??= _send().whenComplete(() => _sending = null);
  }

  /// Sends the last change once and then stays quiet.
  Future<void> close() {
    onBehind = onTooLarge = null;
    _closed = true;
    return flush();
  }

  /// Tries again while the lesson is open: after 5 seconds, and twice as long
  /// each time up to about ten minutes.
  void _later(void Function() what) {
    if (_closed) return;
    _again?.cancel();
    final wait = Duration(seconds: 5 << (_failures < 7 ? _failures++ : 7));
    _again = Timer(wait, what);
  }

  Future<void> _send() async {
    while (_latest != null) {
      final book = _latest!;
      _latest = null;
      final now = marks(book);
      if (_known(book, now) || _empty(book)) {
        _fits(true);
        continue;
      }
      final String content;
      try {
        content = book.save(limit: limit, shared: true);
      } on SceneConflict {
        // The next change may make it fit.
        _fits(false);
        continue;
      }
      _fits(true);
      final SceneReceipt receipt;
      try {
        receipt = await _lessons
            .saveDrawings(
              _threadId,
              expectedRevision: book.agreed?.revision ?? 0,
              book: content,
            )
            .timeout(_patience);
      } on Exception catch (reason) {
        _latest ??= book;
        // Without a session it waits for the next change or visit.
        if (reason != AuthFailure.expired) _later(() => unawaited(flush()));
        return;
      }
      _failures = 0;
      if (receipt.conflict) {
        _behind = true;
        onBehind?.call();
        return;
      }
      book.agreed = (revision: receipt.revision, marks: now);
      try {
        await _agree(book.agreed!);
      } on Exception {
        // Without it, a drawing that differs is kept twice rather than lost.
      }
    }
  }

  void _fits(bool fits) {
    if (_tooLarge == !fits) return;
    _tooLarge = !fits;
    onTooLarge?.call();
  }

  static bool same(List<String> a, List<String> b) =>
      a.length == b.length &&
      [for (final (i, mark) in a.indexed) b[i] == mark].every((same) => same);
}
