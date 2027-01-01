import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:learner_ui/picture.dart' show PictureFailure;
import 'package:learner_ui/connection.dart' show Provider;

import 'visit.dart';

typedef Account = ({String id, String email});
typedef ActiveLesson = ({
  String threadId,
  String provider,
  bool tutorFirst,
  String? title,
});

enum AuthFailure implements Exception {
  expired('Please sign in again.'),
  invalidCode('That code didn’t work. Check it or request a new one.'),
  invalidEmail('Check your email address and try again.'),
  codeNotSent(
    'We couldn’t send your code. Wait a minute, then tap Send code again.',
  ),
  limited('Too many attempts. Wait a minute and try again.'),
  storage(
    'Flawlezz needs secure storage to sign in. Unlock your device’s keyring or keychain, then try again.',
  ),
  unavailable('Couldn’t reach Flawlezz. Check your connection and try again.');

  const AuthFailure(this.message);
  final String message;
}

class Auth {
  Auth(
    this.client, {
    required this.site,
    required this.deployment,
    this.storage = const FlutterSecureStorage(
      mOptions: MacOsOptions(
        // macOS names it when it asks for the password after an update.
        accountName: 'Flawlezz',
        // The other Keychain needs a paid Apple account.
        usesDataProtectionKeychain: false,
      ),
    ),
  });

  final http.Client client;
  final Uri site, deployment;
  final FlutterSecureStorage storage;
  static const _signIn = 'flawlezz.session.';
  String get _key => '$_signIn${site.origin}';

  /// Whether what is kept under this key signs the learner in.
  static bool isSignIn(String key) => key.startsWith(_signIn);

  String get _lessonKey => 'flawlezz.lesson.${site.origin}';

  String get _homeKey => 'flawlezz.home.${site.origin}';

  Future<void> rememberHome(String accountId, HomeVisit visit) async {
    try {
      await storage.write(
        key: _homeKey,
        value: jsonEncode({
          'deployment': deployment.origin,
          'account': accountId,
          ...visit.encode(),
        }),
      );
    } on Exception {
      throw AuthFailure.storage;
    }
  }

  Future<HomeVisit?> homeVisit(String accountId) async {
    try {
      final raw = await storage.read(key: _homeKey);
      if (raw == null) return null;
      final data = jsonDecode(raw);
      if (data is Map &&
          data['deployment'] == deployment.origin &&
          data['account'] == accountId) {
        final visit = HomeVisit.decode(data);
        if (visit != null) return visit;
      }
    } on FormatException {
      // Never infer a payer from a damaged record.
    } on Exception {
      throw AuthFailure.storage;
    }
    await forgetHome();
    return null;
  }

  Future<void> forgetHome() async {
    try {
      await storage.delete(key: _homeKey);
    } on Exception {
      throw AuthFailure.storage;
    }
  }

  Future<void> rememberLesson(String accountId, ActiveLesson lesson) async {
    try {
      await storage.write(
        key: _lessonKey,
        value: jsonEncode({
          'deployment': deployment.origin,
          'account': accountId,
          'threadId': lesson.threadId,
          'provider': lesson.provider,
          'tutorFirst': lesson.tutorFirst,
          'title': ?lesson.title,
        }),
      );
    } on Exception {
      throw AuthFailure.storage;
    }
  }

  Future<ActiveLesson?> activeLesson(String accountId) async {
    final String? raw;
    try {
      raw = await storage.read(key: _lessonKey);
    } on Exception {
      throw AuthFailure.storage;
    }
    if (raw == null) return null;
    try {
      final row = jsonDecode(raw);
      if (row
          case {
            'deployment': String origin,
            'account': String owner,
            'threadId': String threadId,
            'provider': String provider,
          }
          when origin == deployment.origin &&
              owner == accountId &&
              threadId.trim().isNotEmpty &&
              (provider == 'trial' ||
                  Provider.values.asNameMap().containsKey(provider))) {
        return (
          threadId: threadId,
          provider: provider,
          tutorFirst: row['tutorFirst'] == true,
          title: switch (row['title']) {
            final String title when title.trim().isNotEmpty => title,
            _ => null,
          },
        );
      }
    } on FormatException {
      // Discard damaged records just like a record from another account.
    }
    await forgetLesson();
    return null;
  }

  Future<void> forgetLesson() async {
    try {
      await storage.delete(key: _lessonKey);
    } on Exception {
      throw AuthFailure.storage;
    }
  }

  static Uri? origin(String value) {
    final uri = Uri.tryParse(value);
    if (uri == null ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        (uri.path.isNotEmpty && uri.path != '/')) {
      return null;
    }
    if (uri.scheme == 'https' ||
        (kDebugMode &&
            uri.scheme == 'http' &&
            const ['localhost', '127.0.0.1', '::1'].contains(uri.host))) {
      return uri;
    }
    return null;
  }

  Future<http.Response> _request(
    String path, {
    Map<String, Object>? body,
    String? bearer,
  }) async {
    final url = site.resolve('/api/auth/$path');
    final request = http.Request(body == null ? 'GET' : 'POST', url)
      ..followRedirects = false;
    request.headers['Content-Type'] = 'application/json';
    if (bearer != null) request.headers['Authorization'] = 'Bearer $bearer';
    if (body != null) request.body = jsonEncode(body);
    final response = await client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 15));
    if (response.statusCode == 429) throw AuthFailure.limited;
    if (response.statusCode == 400 && path == 'sign-in/email-otp') {
      throw AuthFailure.invalidCode;
    }
    if (response.statusCode == 400 &&
        path == 'email-otp/send-verification-otp') {
      throw AuthFailure.invalidEmail;
    }
    if (response.statusCode == 502 &&
        path == 'email-otp/send-verification-otp') {
      throw AuthFailure.codeNotSent;
    }
    if (response.statusCode != 200 &&
        !(bearer != null && response.statusCode == 401)) {
      throw AuthFailure.unavailable;
    }
    return response;
  }

  Future<void> sendCode(String email) async {
    await _request(
      'email-otp/send-verification-otp',
      body: {'email': email, 'type': 'sign-in'},
    );
  }

  Future<void> verify(String email, String code) async {
    final response = await _request(
      'sign-in/email-otp',
      body: {'email': email, 'otp': code},
    );
    final token = response.headers['set-auth-token'];
    if (token == null || token.isEmpty) throw AuthFailure.unavailable;
    _forgetJwt();
    try {
      await storage.write(key: _key, value: token);
    } on Exception {
      try {
        await _revoke(token);
      } on Exception {
        throw AuthFailure.storage;
      }
      throw AuthFailure.storage;
    }
  }

  Future<String?> _read() async {
    try {
      return await storage.read(key: _key);
    } on Exception {
      throw AuthFailure.storage;
    }
  }

  Future<void> _clear() async {
    _forgetJwt();
    await forgetLesson();
    await forgetHome();
    try {
      await storage.delete(key: _key);
    } on Exception {
      throw AuthFailure.storage;
    }
  }

  /// Exchange the stored session for a fresh deployment token, including on
  /// future stream reconnects. Never store this token alongside the session.
  ///
  /// Calls share one token for a few minutes, in memory only. [fresh] asks for
  /// a new one, for when the server no longer accepts the last.
  Future<String> jwt({bool fresh = false}) {
    if (_shared case final last?
        when !fresh && DateTime.now().isBefore(last.until)) {
      return Future.value(last.token);
    }
    _shared = null;
    if (_exchange case final running?) return running;
    late final Future<String> mine;
    mine = _newJwt().then((token) {
      // Signing out in the meantime retires the answer.
      if (identical(_exchange, mine)) {
        if (_sharedUntil(token) case final until?) {
          _shared = (token: token, until: until);
        }
      }
      return token;
    });
    _exchange = mine;
    void done() {
      if (identical(_exchange, mine)) _exchange = null;
    }

    mine.then((_) => done(), onError: (_) => done());
    return mine;
  }

  ({String token, DateTime until})? _shared;
  Future<String>? _exchange;

  /// A token without a readable expiry is used once.
  static DateTime? _sharedUntil(String token) {
    try {
      final body = utf8.decode(
        base64Url.decode(base64Url.normalize(token.split('.')[1])),
      );
      if (jsonDecode(body) case {'exp': final int seconds}) {
        final end = DateTime.fromMillisecondsSinceEpoch(
          seconds * 1000,
        ).subtract(const Duration(minutes: 2));
        final soon = DateTime.now().add(const Duration(minutes: 4));
        return end.isBefore(soon) ? end : soon;
      }
    } on Exception {
      return null;
    } on RangeError {
      return null;
    }
    return null;
  }

  void _forgetJwt() {
    _shared = null;
    _exchange = null;
  }

  Future<String> _newJwt() async {
    final session = await _read();
    if (session == null) {
      await _clear();
      throw AuthFailure.expired;
    }
    final response = await _request('convex/token', bearer: session);
    if (response.statusCode == 401) return expire();
    if (jsonDecode(response.body) case {
      'token': String token,
    } when token.isNotEmpty) {
      return token;
    }
    throw AuthFailure.unavailable;
  }

  Future<Never> expire() async {
    await _clear();
    throw AuthFailure.expired;
  }

  Future<Account?> restore() async {
    try {
      final me = await Convex(this, await jwt()).query('auth:me');
      if (me == null) {
        await _clear();
        return null;
      }
      if (me case {'id': String id, 'email': String email} when id.isNotEmpty) {
        return (id: id, email: email);
      }
      throw AuthFailure.unavailable;
    } on AuthFailure catch (failure) {
      if (failure == AuthFailure.expired) return null;
      rethrow;
    }
  }

  Future<void> _revoke(String session) async {
    await _request('sign-out', bearer: session, body: {});
  }

  Future<void> signOut() async {
    final session = await _read();
    _forgetJwt();
    if (session != null) await _revoke(session);
    await _clear();
  }
}

/// Only known application errors cross the transport boundary.
enum Rejection implements Exception { invite, trial, key }

enum MaterialFailure implements Exception {
  full('Your Library is full. Remove a text before adding another.'),
  removed(
    'This text is no longer in your Library. Go back and reopen the Library.',
  ),
  lessonFull(
    'This lesson already has three pasted texts. Start a new lesson to paste another.',
  ),
  tooLong('This document is too long. Add just the part you want to study.'),
  empty('This document has nothing to read.');

  const MaterialFailure(this.message);
  final String message;
}

enum HomeFailure implements Exception { changed }

enum LessonFailure implements Exception { inaccessible }

/// The server read this save and will never accept it. Do not repeat it.
enum SceneFailure implements Exception { refused }

enum LessonRejection implements Exception {
  missingTrial('You have no active trial.'),
  ended('Your trial has ended.'),
  exhausted('You’ve used all your trial credit.'),
  weekly(
    'You’ve used this week’s credit. Check Connections for your next refill.',
  ),
  missingKey('This key is no longer connected.');

  const LessonRejection(this.message);
  final String message;
}

/// One short-lived batch of calls with the same identity.
class Convex {
  Convex(this.auth, this._jwt);
  static const _patience = Duration(seconds: 15);
  final Auth auth;
  String _jwt;

  Future<Object?> query(String path, [Map<String, Object> args = const {}]) =>
      _call('query', path, args);
  Future<Object?> action(
    String path,
    Map<String, Object> args, {
    Duration patience = _patience,
  }) => _call('action', path, args, patience: patience);
  Future<Object?> mutation(String path, Map<String, Object> args) =>
      _call('mutation', path, args);

  /// The server did nothing for a token it does not accept, so the call can
  /// be repeated once with a new one. Getting that ends a session that is over.
  Future<Object?> _signIn(
    String kind,
    String path,
    Map<String, Object> args,
    bool again,
    Duration patience,
  ) async {
    if (again) return auth.expire();
    _jwt = await auth.jwt(fresh: true);
    return _call(kind, path, args, again: true, patience: patience);
  }

  Future<Object?> _call(
    String kind,
    String path,
    Map<String, Object> args, {
    bool again = false,
    Duration patience = _patience,
  }) async {
    final request = http.Request('POST', auth.deployment.resolve('/api/$kind'))
      ..followRedirects = false
      ..headers['Content-Type'] = 'application/json'
      ..headers['Authorization'] = 'Bearer $_jwt'
      ..body = jsonEncode({'path': path, 'args': args, 'format': 'json'});
    final response = await auth.client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(patience);
    if (response.statusCode == 401) {
      return _signIn(kind, path, args, again, patience);
    }
    if (response.statusCode == 429) throw AuthFailure.limited;
    if (response.statusCode != 200 && response.statusCode != 560) {
      throw AuthFailure.unavailable;
    }
    switch (jsonDecode(utf8.decode(response.bodyBytes))) {
      case {'status': 'success', 'value': final value}
          when response.statusCode == 200:
        return value;
      case {'status': 'error', 'errorData': final reason}:
        switch (reason) {
          case 'Sign in first':
            return _signIn(kind, path, args, again, patience);
          case 'Your Library is full: remove a material first':
            throw MaterialFailure.full;
          case 'This material is not in your Library':
            throw MaterialFailure.removed;
          case 'This lesson already has three texts':
            throw MaterialFailure.lessonFull;
          case 'This document is too long':
            throw MaterialFailure.tooLong;
          case 'This document has nothing to read':
            throw MaterialFailure.empty;
          case 'Proposal changed':
            throw HomeFailure.changed;
          case 'This lesson is not yours':
            throw LessonFailure.inaccessible;
          case 'This picture is gone':
            throw PictureFailure.gone;
          case 'You have no trial':
            throw LessonRejection.missingTrial;
          case 'Your trial has ended':
            throw LessonRejection.ended;
          case 'Your trial budget is used up':
            throw LessonRejection.exhausted;
          case 'Your weekly allowance is used up':
            throw LessonRejection.weekly;
          case 'Connect a model first':
            throw LessonRejection.missingKey;
          case 'That invite code does not work':
            throw Rejection.invite;
          case 'You already have a trial':
            throw Rejection.trial;
          case 'That does not look like an API key':
            throw Rejection.key;
          // Only a deliberate refusal carries a message. A crash does not.
          case String() when path == 'scenes:save':
            throw SceneFailure.refused;
        }
    }
    throw AuthFailure.unavailable;
  }
}
