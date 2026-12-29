import 'dart:async';
import 'dart:convert';

import 'auth.dart';
import 'drawing_sync.dart';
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

  static const _drawings = '.network', _agreed = '.network.sync';

  /// Leaves none of this account's drawings on the device, for when the
  /// learner signs out. Work that is not saved with the account yet stays,
  /// and is there again for the same account.
  Future<void> forgetDrawings() async {
    final storage = _auth.storage;
    // The list in a key ends with the lesson.
    final mine = _key('').replaceFirst(RegExp(r'""\]$'), '');
    try {
      final all = await storage.readAll().timeout(patience);
      for (final MapEntry(:key, :value) in all.entries.toList()) {
        if (!key.startsWith(mine) || !key.endsWith(_drawings)) continue;
        final agreed = key.replaceFirst(_drawings, _agreed, key.length - 8);
        if (!DrawingSync.safe(value, all[agreed])) continue;
        await storage.delete(key: key).timeout(patience);
        await storage.delete(key: agreed).timeout(patience);
      }
    } on Exception {
      // Signing out goes on without it.
    }
  }

  NetworkDraft network(String threadId) {
    final key = '${_key(threadId)}$_drawings';
    return NetworkDraft(
      _auth.storage,
      key,
      sync: switch (_lessons) {
        final lessons? => () => DrawingSync(
          lessons,
          threadId,
          _auth.storage,
          '${_key(threadId)}$_agreed',
        ),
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
