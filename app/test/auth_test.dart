import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:learner/auth.dart';
import 'package:learner/main.dart';
import 'package:material_ui/material_ui.dart';

import 'connection_pump.dart';

Auth fixture(Future<http.Response> Function(http.Request) handler) => Auth(
  MockClient(handler),
  site: Uri.parse('https://example.test'),
  deployment: Uri.parse('https://api.example.test'),
);

void main() {
  const key = 'flawlezz.session.https://example.test';
  setUp(() => FlutterSecureStorage.setMockInitialValues({key: 'fixture'}));

  testWidgets(
    'email, wrong code, retry, verified handoff, restart and sign out',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      final requests = <String>[];
      final auth = fixture((request) async {
        requests.add(request.url.path);
        expect(request.followRedirects, isFalse);
        expect(
          request.url.host,
          request.url.path == '/api/query'
              ? 'api.example.test'
              : 'example.test',
        );
        switch (request.url.path) {
          case '/api/auth/email-otp/send-verification-otp':
            expect(jsonDecode(request.body), {
              'email': 'sam@example.test',
              'type': 'sign-in',
            });
            return http.Response('{}', 200);
          case '/api/auth/sign-in/email-otp':
            if (jsonDecode(request.body)['otp'] == '111111') {
              return http.Response('{}', 400);
            }
            expect(jsonDecode(request.body), {
              'email': 'sam@example.test',
              'otp': '012345',
            });
            return http.Response(
              '{}',
              200,
              headers: {'set-auth-token': 'fixture'},
            );
          case '/api/auth/convex/token':
            expect(request.method, 'GET');
            expect(request.headers['Authorization'], 'Bearer fixture');
            return http.Response('{"token":"short-lived"}', 200);
          case '/api/query':
            expect(request.headers['Authorization'], 'Bearer short-lived');
            switch (jsonDecode(request.body)['path']) {
              case 'keys:list':
                return http.Response('{"status":"success","value":[]}', 200);
              case 'trials:mine':
                return http.Response('{"status":"success","value":null}', 200);
              case 'logs:kept':
                return http.Response('{"status":"success","value":true}', 200);
              case 'auth:me':
                break;
              default:
                fail('Unexpected query');
            }
            return http.Response(
              '{"status":"success","value":{"id":"sam","email":"sam@example.test"}}',
              200,
            );
          case '/api/auth/sign-out':
            expect(request.method, 'POST');
            expect(request.headers['Authorization'], 'Bearer fixture');
            return http.Response('{}', 200);
          default:
            fail('Unexpected request');
        }
      });
      Future<void> tap(String label) async {
        await tester.pump();
        await tester.ensureVisible(find.text(label));
        await tester.tap(find.text(label));
        await tester.pumpThroughConnection();
      }

      await tester.pumpWidget(Learner(auth: auth));
      await tester.pumpThroughConnection();
      await tap('Send code');
      expect(requests, isEmpty);
      await tester.enterText(find.byType(TextField), ' sam@example.test ');
      await tap('Send code');
      await tester.enterCode('111111');
      // The sixth digit submits the code.
      await tester.pumpThroughConnection();
      expect(find.text(AuthFailure.invalidCode.message), findsOneWidget);
      await tester.enterCode('012 345');
      await tester.pumpThroughConnection();
      expect(find.text('Set up your tutor'), findsOneWidget);
      expect(await auth.storage.readAll(), {key: 'fixture'});
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(Learner(auth: auth));
      await tester.pumpThroughConnection();
      expect(find.text('Signed in as sam@example.test'), findsOneWidget);
      await tap('Sign out');
      expect(find.text('Send code'), findsOneWidget);
      expect(requests.last, '/api/auth/sign-out');
      expect(await auth.storage.readAll(), isEmpty);
    },
  );

  testWidgets('a code that was not sent keeps the learner on the email step', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    final auth = fixture((_) async => http.Response('private response', 502));
    await tester.pumpWidget(Learner(auth: auth));
    await tester.pumpThroughConnection();
    await tester.enterText(find.byType(TextField), 'sam@example.test');
    await tester.pump();
    await tester.ensureVisible(find.text('Send code'));
    await tester.tap(find.text('Send code'));
    await tester.pumpThroughConnection();
    expect(find.text(AuthFailure.codeNotSent.message), findsOneWidget);
    expect(find.text('Send code'), findsOneWidget);
  });

  test('expired session or missing learner clears storage', () async {
    final expired = fixture((_) async => http.Response('{}', 401));
    expect(await expired.restore(), isNull);
    expect(await expired.storage.readAll(), isEmpty);
    FlutterSecureStorage.setMockInitialValues({key: 'fixture'});
    final revoked = fixture(
      (request) async => http.Response(
        request.url.path == '/api/query'
            ? '{"status":"success","value":null}'
            : '{"token":"jwt"}',
        200,
      ),
    );
    expect(await revoked.restore(), isNull);
    expect(await revoked.storage.readAll(), isEmpty);
  });

  test('a refused token is replaced once before the session ends', () async {
    for (final refusal in [
      http.Response('{}', 401),
      http.Response('{"status":"error","errorData":"Sign in first"}', 560),
    ]) {
      for (final renewed in [true, false]) {
        FlutterSecureStorage.setMockInitialValues({key: 'fixture'});
        var tokens = 0;
        final calls = <String>[];
        final auth = fixture((request) async {
          if (request.url.path != '/api/mutation') {
            return http.Response('{"token":"jwt${++tokens}"}', 200);
          }
          calls.add(request.headers['Authorization']!);
          return renewed && calls.length > 1
              ? http.Response('{"status":"success","value":1}', 200)
              : refusal;
        });
        final answer = Convex(auth, await auth.jwt()).mutation('a:b', {});
        await (renewed
            ? expectLater(answer, completion(1))
            : expectLater(answer, throwsA(AuthFailure.expired)));
        expect(calls, ['Bearer jwt1', 'Bearer jwt2']);
        expect(await auth.storage.readAll(), renewed ? isNotEmpty : isEmpty);
      }
    }
  });

  testWidgets(
    'a failed restore allows offline study without losing the session',
    (tester) async {
      final auth = fixture((_) async => http.Response('private response', 503));
      await tester.pumpWidget(Learner(auth: auth));
      await tester.pumpThroughConnection();
      expect(find.textContaining('We couldn’t check your'), findsOneWidget);
      final offline = find.text('Try a sample lesson');
      await tester.ensureVisible(offline);
      await tester.tap(offline);
      await tester.pumpThroughConnection();
      expect(find.text('Offline lesson'), findsOneWidget);
      await tester.tap(find.byTooltip('Leave lesson'));
      await tester.pumpThroughConnection();
      expect(find.text('Try again'), findsOneWidget);
      expect(await auth.storage.readAll(), {key: 'fixture'});
    },
  );

  test('calls share one token until sign-out', () async {
    var given = 0;
    String token() {
      final exp = DateTime.now().add(const Duration(minutes: 15));
      final body = base64Url.encode(
        utf8.encode(
          jsonEncode({'exp': exp.millisecondsSinceEpoch ~/ 1000, 'n': given++}),
        ),
      );
      return 'head.$body.sign';
    }

    final auth = fixture(
      (request) async => request.url.path == '/api/auth/convex/token'
          ? http.Response(jsonEncode({'token': token()}), 200)
          : http.Response('{}', 200),
    );
    final [first, second] = await Future.wait([auth.jwt(), auth.jwt()]);
    expect(second, first);
    expect(await auth.jwt(), first);
    expect(await auth.jwt(fresh: true), isNot(first));
    expect(given, 2);
    await auth.signOut();
    await expectLater(auth.jwt(), throwsA(AuthFailure.expired));
  });

  test('temporary failures preserve the session for retry', () async {
    final auth = fixture((_) async => http.Response('private response', 503));
    await expectLater(auth.restore(), throwsA(AuthFailure.unavailable));
    await expectLater(auth.signOut(), throwsA(AuthFailure.unavailable));
    expect(await auth.storage.readAll(), {key: 'fixture'});
  });

  test('rate limits do not expose server responses', () async {
    final auth = fixture((_) async => http.Response('private response', 429));
    await expectLater(
      auth.sendCode('sam@example.test'),
      throwsA(AuthFailure.limited),
    );
  });

  test('rejects insecure or ambiguous deployments', () {
    for (final value in [
      '',
      'http://example.test',
      'https://user@example.test',
      'https://example.test/path',
    ]) {
      expect(Auth.origin(value), isNull);
    }
    expect(Auth.origin('https://example.test'), isNotNull);
  });
}
