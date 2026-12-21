import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:learner/auth.dart';
import 'package:learner/main.dart';
import 'package:material_ui/material_ui.dart';

const session = {'flawlezz.session.https://example.test': 'session'};
const minimumKey = 'test1234';

class Server {
  late final auth = Auth(
    MockClient(handle),
    site: Uri.https('example.test'),
    deployment: Uri.https('api.example.test'),
  );
  int tokens = 0;
  bool logging = true;
  bool offline = false;
  bool expireToken = false;
  int? reject;
  int redemptions = 0;
  int saves = 0;
  String? lessonError;
  final starts = <String>[];
  List<Object> keys = [];
  Map<String, Object>? trial;

  Future<http.Response> handle(http.Request request) async {
    expect(request.followRedirects, isFalse);
    if (request.url.host == 'example.test') {
      expect(request.headers['Authorization'], 'Bearer session');
      if (request.url.path == '/api/auth/sign-out') {
        return http.Response('{}', 200);
      }
      expect(request.url.path, '/api/auth/convex/token');
      if (expireToken) return http.Response('{}', 401);
      return http.Response('{"token":"jwt-${++tokens}"}', 200);
    }
    expect(request.url.host, 'api.example.test');
    expect(request.headers['Authorization'], 'Bearer jwt-$tokens');
    final body = jsonDecode(request.body);
    final path = body['path'];
    final args = body['args'];
    expect(body['format'], 'json');
    expect(request.url.path, switch (path) {
      'keys:save' => '/api/action',
      'lessons:start' || 'trials:redeem' || 'logs:keep' => '/api/mutation',
      _ => '/api/query',
    });
    if (request.url.path == '/api/query') expect(args, isEmpty);
    http.Response success(Object? value) =>
        http.Response(jsonEncode({'status': 'success', 'value': value}), 200);
    http.Response error(String data, int status) => http.Response(
      jsonEncode({
        'status': 'error',
        'errorData': data,
        'errorMessage': 'private details',
      }),
      status,
    );
    if (reject != null) return error('Sign in first', reject!);
    switch (path) {
      case 'lessons:start':
        starts.add(args['provider']);
        return error(lessonError!, 560);
      case 'auth:me':
        return success({'email': 'sam@example.test'});
      case 'keys:list':
        return offline ? http.Response('private details', 503) : success(keys);
      case 'trials:mine':
        return success(trial);
      case 'logs:kept':
        return success(logging);
      case 'logs:keep':
        logging = args['on'];
        return success(null);
      case 'keys:save':
        saves++;
        expect(args, {'provider': 'google', 'key': minimumKey});
        keys = [
          {'provider': 'google', 'hint': '1234'},
        ];
        return success(null);
      case 'trials:redeem':
        redemptions++;
        if (args['code'] == 'wrong') {
          return error('That invite code does not work', 560);
        }
        expect(args, {'code': 'FLZ-fixture'});
        trial = {
          'active': true,
          'budgetUsd': 10,
          'spentUsd': 2.5,
          'endsAt': 1800000000000,
        };
        return success(null);
      default:
        fail('Unexpected function $path');
    }
  }
}

void main() {
  late Server server;
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({...session});
    server = Server();
  });

  Future<void> start(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(Learner(auth: server.auth));
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, String label) async {
    final target = find.text(label).last;
    await t.ensureVisible(target);
    await t.tap(target);
    await t.pumpAndSettle();
  }

  testWidgets(
    'phone saves a masked key, restores only the hint and log choice',
    (t) async {
      t.view
        ..physicalSize = const Size(375, 812)
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await start(t);
      expect(t.widget<TextField>(find.byType(TextField)).obscureText, isTrue);
      await tap(t, 'Anthropic');
      await tap(t, 'Google');
      await t.enterText(find.byType(TextField), 'short');
      await tap(t, 'Save key');
      expect(server.saves, 0);
      await t.enterText(find.byType(TextField), ' $minimumKey ');
      await tap(t, 'Keep lesson logs');
      expect(server.logging, isFalse);
      await tap(t, 'Save key');
      expect(server.saves, 1);
      expect(server.tokens, 6);
      expect(find.text('Google key saved •••• 1234'), findsOneWidget);
      expect(await server.auth.storage.readAll(), session);
      await start(t);
      expect(find.text('Model connected'), findsOneWidget);
      expect(
        t.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isFalse,
      );
      await tap(t, 'Change connection');
      expect(
        t.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      await tap(t, 'Sign out');
      expect(await server.auth.storage.readAll(), isEmpty);
    },
  );

  testWidgets(
    'an ended trial allows another invite, failed refresh never replays redemption',
    (t) async {
      server.trial = {
        'active': false,
        'budgetUsd': 10,
        'spentUsd': 10,
        'endsAt': 1800000000000,
      };
      await start(t);
      expect(find.text('Your trial budget is used up.'), findsOneWidget);
      await t.enterText(find.byType(TextField), minimumKey);
      await tap(t, 'Invite');
      expect(
        t.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      await t.enterText(find.byType(TextField), 'wrong');
      await tap(t, 'Redeem invite');
      expect(find.textContaining('Check the invite'), findsOneWidget);
      expect(find.textContaining('private details'), findsNothing);
      server.offline = true;
      await t.enterText(find.byType(TextField), 'FLZ-fixture');
      await tap(t, 'Redeem invite');
      server.offline = false;
      await tap(t, 'Try again');
      expect(server.redemptions, 2);
      expect(find.text('\$7.50 left of \$10.00'), findsOneWidget);
      await start(t);
      expect(find.text('Model connected'), findsOneWidget);
    },
  );

  testWidgets('choosing a payer opens an empty draft without a mutation', (
    t,
  ) async {
    server.keys = [
      {'provider': 'openai', 'hint': '1234'},
    ];
    server.trial = {
      'active': true,
      'budgetUsd': 10,
      'spentUsd': 2,
      'endsAt': 1800000000000,
    };
    await start(t);
    for (final label in ['Hosted trial', 'My OpenAI key']) {
      final tokens = server.tokens;
      await tap(t, label);
      expect(find.text('Your request'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'Draft');
      expect(server.tokens, tokens);
      await t.tap(find.byTooltip('Leave lesson'));
      await t.pumpAndSettle();
      expect(find.text('Model connected'), findsOneWidget);
      expect(find.text('Draft'), findsNothing);
    }
  });

  for (final (error, message) in [
    ('Your trial has ended', 'Your trial has ended.'),
    ('Your trial budget is used up', 'Your trial budget is used up.'),
    ('You have no trial', 'You have no active trial.'),
    ('Connect a model first', 'This key is no longer connected.'),
  ]) {
    testWidgets(
      'start rejection preserves draft through explicit connection choice ($error)',
      (t) async {
        final key = error == 'Connect a model first';
        server.lessonError = error;
        server.keys = [
          {'provider': 'openai', 'hint': '1234'},
        ];
        server.trial = {
          'active': true,
          'budgetUsd': 10,
          'spentUsd': 2,
          'endsAt': 1800000000000,
        };
        await start(t);
        await tap(t, key ? 'My OpenAI key' : 'Hosted trial');
        await t.enterText(find.byType(TextField), 'Study trees');
        await t.pump();
        await t.tap(find.byTooltip('Send request'));
        await t.pumpAndSettle();
        expect(find.text(message), findsOneWidget);
        expect(find.text('Study trees'), findsOneWidget);
        expect(find.byTooltip('Send request'), findsNothing);
        expect(find.text('Reconnect'), findsNothing);
        await tap(t, 'Choose a connection');
        await tap(t, key ? 'Hosted trial' : 'My OpenAI key');
        expect(find.text('Study trees'), findsOneWidget);
        expect(find.byTooltip('Send request'), findsOneWidget);
        expect(server.starts, [key ? 'openai' : 'trial']);
      },
    );
  }

  for (final status in [401, 560, 200]) {
    testWidgets('invalid Convex session ($status) returns to email', (t) async {
      await start(t);
      server.reject = status;
      await tap(t, 'Keep lesson logs');
      expect(find.text(AuthFailure.expired.message), findsOneWidget);
      expect(find.text('Send code'), findsOneWidget);
      expect(await server.auth.storage.readAll(), isEmpty);
    });
  }

  testWidgets('expired bearer cannot submit a key', (t) async {
    await start(t);
    server.expireToken = true;
    await t.enterText(find.byType(TextField), minimumKey);
    await tap(t, 'Save key');
    expect(server.saves, 0);
    expect(find.text('Send code'), findsOneWidget);
  });

  testWidgets('malformed key metadata is hidden and sign-out still works', (
    t,
  ) async {
    server.keys = [
      {'provider': 'google', 'hint': 'private details'},
    ];
    await start(t);
    expect(find.textContaining('private details'), findsNothing);
    expect(find.text('Try again'), findsOneWidget);
    await tap(t, 'Sign out');
    expect(find.text('Send code'), findsOneWidget);
  });
}
