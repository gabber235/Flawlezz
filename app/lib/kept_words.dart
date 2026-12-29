import 'dart:async';
import 'dart:convert';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Keeps the words of one unsent message on this device while they are typed
/// or spoken, so minutes of thinking aloud are still there after the app was
/// closed or stopped working. An empty message leaves nothing behind.
///
/// Best effort: a locked or full store never throws and never takes longer
/// than [patience]. Pictures and texts that go along are not kept.
class KeptWords {
  /// [about] names what the words belong to. Words kept for anything else are
  /// never given back.
  KeptWords(this._storage, this._key, this._draft, this._about)
    : _text = _draft.text {
    // Words that came from elsewhere are not on this device yet.
    if (_text.isNotEmpty) _timer = Timer(pace, save);
    _draft.addListener(_changed);
    _lifecycle = AppLifecycleListener(
      onInactive: save,
      onExitRequested: () async {
        await save();
        return AppExitResponse.exit;
      },
    );
  }

  static const patience = Duration(seconds: 5);

  /// Speech changes the draft many times a second. This is the most that can
  /// be lost when the app stops without warning.
  static const pace = Duration(seconds: 2);

  final FlutterSecureStorage _storage;
  final String _key;
  final TextEditingController _draft;
  final String Function() _about;
  late final AppLifecycleListener _lifecycle;
  String _text;

  /// What the device holds, or null when that is not known.
  late String? _saved = _text.isEmpty ? '' : null;
  Timer? _timer;
  Future<void> _queue = Future.value();

  /// What was kept earlier, or null when there is nothing or the learner has
  /// already begun something else.
  Future<String?> restore() async {
    if (_text.isNotEmpty) return null;
    try {
      final raw = await _storage.read(key: _key).timeout(patience);
      if (raw == null || _text.isNotEmpty) return null;
      if (jsonDecode(raw) case {
        'about': final String about,
        'text': final String text,
      } when about == _about() && text.trim().isNotEmpty) {
        return _saved = text;
      }
      await _storage.delete(key: _key).timeout(patience);
    } on Exception {
      // The message starts empty, as it would without this.
    }
    return null;
  }

  void _changed() {
    if (_draft.text == _text) return;
    _text = _draft.text;
    if (_text.trim().isEmpty) {
      unawaited(save());
    } else {
      _timer ??= Timer(pace, save);
    }
  }

  /// Keeps the words as they are now.
  Future<void> save() {
    _timer?.cancel();
    _timer = null;
    final text = _text.trim().isEmpty ? '' : _text;
    final about = _about();
    // One after another, so an older version never lands on a newer one.
    return _queue = _queue.then((_) async {
      if (text == _saved) return;
      try {
        await (text.isEmpty
                ? _storage.delete(key: _key)
                : _storage.write(
                    key: _key,
                    value: jsonEncode({'about': about, 'text': text}),
                  ))
            .timeout(patience);
        _saved = text;
      } on Exception {
        // The next change tries again.
      }
    });
  }

  /// Leaves nothing behind, whatever the message still says.
  Future<void> forget() {
    _draft.removeListener(_changed);
    _text = '';
    _saved = null;
    return save();
  }

  /// Call [save] first when the last words have to be kept.
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    _draft.removeListener(_changed);
  }
}
