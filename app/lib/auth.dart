import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

enum AuthFailure implements Exception {
  invalidCode(
    'That code is invalid or expired. Try again or request a new code.',
  ),
  invalidEmail('Check your email address and try again.'),
  limited('Too many attempts. Wait a minute and try again.'),
  storage(
    'Couldn’t access secure storage. Unlock your keychain and try again.',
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
      mOptions: MacOsOptions(usesDataProtectionKeychain: false),
    ),
  });

  final http.Client client;
  final Uri site, deployment;
  final FlutterSecureStorage storage;
  String get _key => 'flawlezz.session.${site.origin}';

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
    String? jwt,
  }) async {
    final url = jwt == null
        ? site.resolve('/api/auth/$path')
        : deployment.resolve('/api/query');
    final request = http.Request(body == null ? 'GET' : 'POST', url)
      ..followRedirects = false;
    request.headers['Content-Type'] = 'application/json';
    if (bearer != null) request.headers['Authorization'] = 'Bearer $bearer';
    if (jwt != null) request.headers['Authorization'] = 'Bearer $jwt';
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
    try {
      await storage.delete(key: _key);
    } on Exception {
      throw AuthFailure.storage;
    }
  }

  Future<String?> restore() async {
    final session = await _read();
    if (session == null) return null;
    final response = await _request('convex/token', bearer: session);
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      if (data is! Map || data['token'] is! String || data['token'] == '') {
        throw AuthFailure.unavailable;
      }
      final token = data['token'] as String;
      final me = await _request(
        'auth:me',
        jwt: token,
        body: {'path': 'auth:me', 'args': {}, 'format': 'json'},
      );
      switch (jsonDecode(me.body)) {
        case {'status': 'success', 'value': {'email': String email}}:
          return email;
        case {'status': 'success', 'value': null}:
          break;
        default:
          throw AuthFailure.unavailable;
      }
    }
    await _clear();
    return null;
  }

  Future<void> _revoke(String session) async {
    await _request('sign-out', bearer: session, body: {});
  }

  Future<void> signOut() async {
    final session = await _read();
    if (session != null) await _revoke(session);
    await _clear();
  }
}
