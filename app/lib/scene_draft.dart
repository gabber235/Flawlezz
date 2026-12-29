import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart' show TextEditingController;

import 'auth.dart';
import 'drawing_sync.dart';
import 'kept_words.dart';
import 'lessons.dart';
import 'network_lesson.dart';

/// Unsaved work and the revision it was based on.
typedef SceneDraft = ({int revision, String scene});

/// Keeps unsaved scenes of one account on this device, in the encrypted
/// storage that also holds the session. They survive a restart and an expired
/// session, and are only ever read back for the same deployment, account and
/// lesson.
///
/// Best effort: a locked or full store never throws and never takes longer
/// than [patience], so saving online goes on without it.
class SceneDrafts {
  SceneDrafts(this._auth, this._accountId, [this._lessons]);

  static const patience = Duration(seconds: 5);

  final Auth _auth;
  final String _accountId;

  /// Takes drawings along to other devices of the learner.
  final Lessons? _lessons;

  /// Opaque ids only. The scene itself is in the encrypted value.
  String _key(String threadId) =>
      'flawlezz.scene.${jsonEncode([_auth.site.origin, _auth.deployment.origin, _accountId, threadId])}';

  static const _drawings = '.network';
  static const _words = '.words';

  /// The words of an unsent answer in this lesson.
  KeptWords words(String threadId, TextEditingController draft) => KeptWords(
    _auth.storage,
    '${_key(threadId)}$_words',
    draft,
    () => threadId,
  );

  /// The words of an unsent message on Home, for the visit with this key.
  /// [onKept] hears that the learner is still at work.
  KeptWords homeWords(
    TextEditingController draft,
    String Function() visit, {
    required void Function() onKept,
  }) => KeptWords(
    _auth.storage,
    '${_key('home')}$_words',
    draft,
    visit,
    onKept: onKept,
  );

  /// Leaves none of this account's drawings and unsent words on the device, for
  /// when the learner signs out. Work that is not saved with the account yet stays,
  /// and is there again for the same account.
  Future<void> forgetAll() async {
    final storage = _auth.storage;
    // The list in a key ends with the lesson.
    final mine = _key('').replaceFirst(RegExp(r'""\]$'), '');
    // Each on its own, so a slow device does not keep the others here.
    await Future.wait([
      for (final key in KeptWords.landing.toList())
        if (key.startsWith(mine)) _try(() => KeptWords.erase(storage, key)),
    ]);
    try {
      final all = await storage.readAll().timeout(patience);
      for (final MapEntry(:key, :value) in all.entries.toList()) {
        if (!key.startsWith(mine)) continue;
        if (!key.endsWith(_words) &&
            !(key.endsWith(_drawings) && DrawingSync.safe(value))) {
          continue;
        }
        await storage.delete(key: key).timeout(patience);
      }
    } on Exception {
      // Signing out goes on without it.
    }
  }

  /// Leaves nothing of a deleted lesson on this device.
  Future<void> forget(String threadId) async {
    await clear(threadId);
    await _try(
      () => KeptWords.erase(_auth.storage, '${_key(threadId)}$_words'),
    );
    await _try(network(threadId).forget);
  }

  NetworkDraft network(String threadId) {
    final key = '${_key(threadId)}$_drawings';
    return NetworkDraft(
      _auth.storage,
      key,
      sync: switch (_lessons) {
        final lessons? => (agree) => DrawingSync(lessons, threadId, agree),
        null => null,
      },
    );
  }

  /// The draft of a lesson. Call it only after the server has confirmed that
  /// the lesson belongs to this account.
  Future<SceneDraft?> read(String threadId) async {
    try {
      final raw = await _auth.storage
          .read(key: _key(threadId))
          .timeout(patience);
      if (raw == null) return null;
      if (jsonDecode(raw) case {
        'revision': final int revision,
        'scene': final String scene,
      } when revision >= 0) {
        return (revision: revision, scene: scene);
      }
    } on Exception {
      // Without a readable draft the saved scene still opens.
    }
    return null;
  }

  /// Returns whether [draft] is now kept on this device.
  Future<bool> write(String threadId, SceneDraft draft) => _try(
    () => _auth.storage.write(
      key: _key(threadId),
      value: jsonEncode({'revision': draft.revision, 'scene': draft.scene}),
    ),
  );

  Future<bool> clear(String threadId) =>
      _try(() => _auth.storage.delete(key: _key(threadId)));

  Future<bool> _try(Future<void> Function() change) async {
    try {
      await change().timeout(patience);
      return true;
    } on Exception {
      return false;
    }
  }
}
