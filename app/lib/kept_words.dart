import 'dart:async';
import 'dart:convert';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Words that were not sent, or were on their way when the app closed. Then
/// [after] is the last turn before them.
typedef Words = ({String text, int? after});

/// Keeps the words of one unsent message on this device while they are typed
/// or spoken, so minutes of thinking aloud are still there after the app was
/// closed or stopped working. An empty message leaves nothing behind.
///
/// Best effort: a locked or full store never throws and never takes longer
/// than [patience]. Pictures and texts that go along are not kept.
class KeptWords {
  /// [about] names what the words belong to. Words kept for anything else are
  /// never given back. [onKept] hears that the learner is still at work.
  KeptWords(
    this._storage,
    this._key,
    this._draft,
    this._about, {
    void Function()? onKept,
  }) : _onKept = onKept,
       _text = _draft.text {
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

  /// Writes the device has not finished, by key. One that takes longer than
  /// [patience] can still land, so [erase] comes after it.
  static final _landing = <String, Future<void>>{};

  final FlutterSecureStorage _storage;
  final String _key;
  final TextEditingController _draft;
  final String Function() _about;
  final void Function()? _onKept;
  late final AppLifecycleListener _lifecycle;
  String _text;
  int? _after;
  bool _touched = false, _closed = false;

  /// What the device holds. Empty means nothing, and null that it is unknown.
  late String? _saved = _text.isEmpty ? '' : null;
  Timer? _timer;
  Future<void>? _saving;

  /// What was kept earlier: the words themselves for an empty message, or only
  /// that the words already there were on their way.
  Future<Words?> restore() async {
    try {
      final raw = await _storage.read(key: _key).timeout(patience);
      if (raw == null || _touched || _closed) return null;
      if (jsonDecode(raw) case {
        'about': final String about,
        'text': final String text,
      } when about == _about() && text.trim().isNotEmpty) {
        if (_text.isNotEmpty && _text != text) return null;
        final after = switch (jsonDecode(raw)) {
          {'after': final int after} => after,
          _ => null,
        };
        _saved = raw;
        _text = text;
        _after = after;
        return (text: text, after: after);
      }
      if (_text.isEmpty) await _write(null);
    } on Exception {
      // The message stays as it is without this.
    }
    return null;
  }

  void _changed() {
    if (_draft.text == _text) return;
    _touched = true;
    // Sending trims the words, which leaves them the same message.
    if (_draft.text.trim() != _text.trim()) _after = null;
    _text = _draft.text;
    if (_text.trim().isEmpty) {
      unawaited(save());
    } else {
      _timer ??= Timer(pace, save);
    }
  }

  /// The words are on their way as the first message after turn [after].
  void sending(int after) {
    _after = after;
    unawaited(save());
  }

  /// Keeps the words as they are now. However many times this is called while
  /// the device is slow, only the latest words are still to be written.
  Future<void> save() {
    _timer?.cancel();
    _timer = null;
    return (_saving ??= _drain().whenComplete(
      () => _saving = null,
    )).timeout(patience, onTimeout: () {});
  }

  String get _wanted => _text.trim().isEmpty
      ? ''
      : jsonEncode({'about': _about(), 'text': _text, 'after': ?_after});

  Future<void> _drain() async {
    try {
      while (!_closed && _wanted != _saved) {
        final value = _wanted;
        await _write(value.isEmpty ? null : value);
        _saved = value;
        if (value.isNotEmpty && !_closed) _onKept?.call();
      }
    } on Exception {
      // The next change tries again.
      _saved = null;
    }
  }

  Future<void> _write(String? value) {
    final landing = value == null
        ? _storage.delete(key: _key)
        : _storage.write(key: _key, value: value);
    final landed = landing.then<void>((_) {}, onError: (Object _) {});
    _landing[_key] = landed;
    landed.whenComplete(() {
      if (_landing[_key] == landed) _landing.remove(_key);
    });
    return landing.timeout(patience);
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
    _closed = true;
    _timer?.cancel();
    _lifecycle.dispose();
    _draft.removeListener(_changed);
  }

  /// The keys that a slow write can still bring back.
  static Iterable<String> get landing => _landing.keys;

  /// Removes what is kept under [key], after a write that is still under way.
  static Future<void> erase(FlutterSecureStorage storage, String key) async {
    await _landing[key];
    await storage.delete(key: key);
  }
}
