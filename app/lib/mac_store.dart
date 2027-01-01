import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';

/// What the app keeps on a Mac: the sign-in in the Keychain, the rest in a file.
///
/// The Keychain trusts only the exact build that saved a value, unless Apple
/// knows who signed the app. Any other build has to ask for the password of the
/// Mac, for each value it reads. So only the sign-in is in there, and after an
/// update it is saved again, which makes the new build the one to trust. That
/// keeps it to one question for each update. With a Developer ID there would be
/// none, and everything can go back to the Keychain.
///
/// The file is in the learner's own Library folder, which macOS closes to other
/// users. Other programs of the learner can read it.
class MacStore extends FlutterSecureStoragePlatform {
  MacStore(
    this._folder, {
    required this.keychain,
    required this.isSignIn,
    this.build = _thisBuild,
  });

  final Future<Directory> Function() _folder;
  final FlutterSecureStoragePlatform keychain;
  final bool Function(String key) isSignIn;

  /// Changes whenever the Keychain sees another app.
  @visibleForTesting
  final Future<String> Function() build;

  /// The signature that the Keychain goes by is part of the program.
  static Future<String> _thisBuild() async =>
      '${await sha256.bind(File(Platform.resolvedExecutable).openRead()).first}';

  /// The build that saved the sign-in, kept in the file.
  static const _savedBy = 'flawlezz.keychain.savedBy';

  final _signIns = <String, String>{};
  Map<String, String>? _values;

  /// Each in turn, so that an earlier write never lands on a later one. The
  /// Keychain has its own, because it can wait for a password.
  final _fileTurn = _Turn(), _keychainTurn = _Turn();

  Future<File> get _file async =>
      File('${(await _folder()).path}/kept-on-this-mac.json');

  Future<Map<String, String>> _load() async {
    if (_values case final values?) return values;
    final file = await _file;
    if (!await file.exists()) return _values = {};
    try {
      if (jsonDecode(utf8.decode(await file.readAsBytes()))
          case final Map<String, dynamic> kept) {
        return _values = {
          for (final MapEntry(:key, :value) in kept.entries)
            if (value is String) key: value,
        };
      }
    } on FormatException {
      // Handled like any other file that is not ours.
    }
    // Nothing can be read from it any more.
    return _values = {};
  }

  Future<void> _save(Map<String, String> values) async {
    final file = await _file;
    await file.parent.create(recursive: true);
    // Renamed into place, so a crash leaves the old file or the new one.
    final next = File('${file.path}.next');
    await next.writeAsString(jsonEncode(values), flush: true);
    await next.rename(file.path);
    _values = values;
  }

  Future<String?> _readFile(String key) =>
      _fileTurn.take(() async => (await _load())[key]);

  Future<void> _writeFile(String key, String value) =>
      _fileTurn.take(() async => _save({...await _load(), key: value}));

  Future<String?> _readSignIn(String key, Map<String, String> options) async {
    if (_signIns[key] case final known?) return known;
    final value = await keychain.read(key: key, options: options);
    if (value == null) return null;
    _signIns[key] = value;
    if (await _readFile(_savedBy) != await build()) {
      try {
        await _saveSignIn(key, value, options);
      } on PlatformException {
        // It was read, so this visit goes on. The next start asks again.
      }
    }
    return value;
  }

  /// Changing a value leaves the build that saved it as the one to trust, so
  /// this replaces it.
  Future<void> _saveSignIn(
    String key,
    String value,
    Map<String, String> options,
  ) async {
    await keychain.delete(key: key, options: options);
    await keychain.write(key: key, value: value, options: options);
    _signIns[key] = value;
    await _writeFile(_savedBy, await build());
  }

  @override
  Future<String?> read({
    required String key,
    required Map<String, String> options,
  }) => isSignIn(key)
      ? _keychainTurn.take(() => _readSignIn(key, options))
      : _readFile(key);

  /// Without the sign-in, which is only ever read by its key.
  @override
  Future<Map<String, String>> readAll({required Map<String, String> options}) =>
      _fileTurn.take(() async => {...await _load()}..remove(_savedBy));

  @override
  Future<bool> containsKey({
    required String key,
    required Map<String, String> options,
  }) => isSignIn(key)
      ? _keychainTurn.take(
          () => keychain.containsKey(key: key, options: options),
        )
      : _fileTurn.take(() async => (await _load()).containsKey(key));

  @override
  Future<void> write({
    required String key,
    required String value,
    required Map<String, String> options,
  }) => isSignIn(key)
      ? _keychainTurn.take(() => _saveSignIn(key, value, options))
      : _writeFile(key, value);

  @override
  Future<void> delete({
    required String key,
    required Map<String, String> options,
  }) => isSignIn(key)
      ? _keychainTurn.take(() async {
          await keychain.delete(key: key, options: options);
          _signIns.remove(key);
        })
      : _fileTurn.take(() async {
          final values = await _load();
          if (values.containsKey(key)) await _save({...values}..remove(key));
        });

  @override
  Future<void> deleteAll({required Map<String, String> options}) async {
    await _keychainTurn.take(() async {
      await keychain.deleteAll(options: options);
      _signIns.clear();
    });
    await _fileTurn.take(() => _save({}));
  }
}

class _Turn {
  Future<void> _last = Future.value();

  Future<T> take<T>(Future<T> Function() work) {
    final turn = _last.then((_) => work());
    _last = turn.then((_) {}, onError: (_) {});
    return turn;
  }
}
