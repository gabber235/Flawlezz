import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:learner/auth.dart';
import 'package:learner/connections.dart';
import 'package:learner/main.dart';
import 'package:learner/lessons.dart';
import 'package:learner/lesson_session.dart';
import 'package:learner_ui/connection.dart';
import 'package:material_ui/material_ui.dart';

const session = {'flawlezz.session.https://example.test': 'session'};
const minimumKey = 'test1234';

class LessonFixture extends Fake implements Lessons {
  final calls = <String>[];
  @override
  Future<String> openHome(String provider, String visitKey) async =>
      throw AuthFailure.unavailable;
  late StreamController<List<Turn>> feed;

  @override
  Future<String> start(String provider) async {
    calls.add('start $provider');
    return 'thread';
  }

  @override
  Future<void> send(String threadId, String text) async {
    calls.add('send $threadId $text');
  }

  @override
  Stream<List<Turn>> watch(String threadId) {
    calls.add('watch $threadId');
    feed = StreamController(onCancel: () async {});
    feed.add([]);
    return feed.stream;
  }
}

class Server {
  late final auth = Auth(
    MockClient(handle),
    site: Uri.https('example.test'),
    deployment: Uri.https('api.example.test'),
  );
  final pages = <(List<Map<String, Object?>>, bool, String)>[];
  final cursors = <String?>[];
  String id = 'sam';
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
      'home:open' ||
      'keys:remove' ||
      'lessons:start' ||
      'trials:redeem' ||
      'logs:keep' => '/api/mutation',
      _ => '/api/query',
    });
    if (request.url.path == '/api/query' && path != 'lessons:list') {
      expect(args, isEmpty);
    }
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
      case 'lessons:list':
        final cursor = args['paginationOpts']['cursor'] as String?;
        expect(args, {
          'paginationOpts': {'numItems': 20, 'cursor': cursor},
        });
        cursors.add(cursor);
        if (pages.isEmpty) return http.Response('unknown function', 404);
        final (rows, done, next) = pages.removeAt(0);
        return success({'page': rows, 'isDone': done, 'continueCursor': next});
      case 'home:open':
        return http.Response('unavailable', 503);
      case 'lessons:start':
        starts.add(args['provider']);
        return error(lessonError!, 560);
      case 'auth:me':
        return success({'id': id, 'email': 'sam@example.test'});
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
      case 'keys:remove':
        expect(args.keys, ['provider']);
        keys.removeWhere((row) => (row as Map)['provider'] == args['provider']);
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

  Future<void> start(WidgetTester t, [Lessons? lessons]) async {
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(Learner(auth: server.auth, lessons: lessons));
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, String label) async {
    final target = find.text(label).last;
    await t.ensureVisible(target);
    await t.tap(target);
    await t.pumpAndSettle();
  }

  const lesson = (threadId: 'thread', provider: 'openai', tutorFirst: false);

  testWidgets('restart only watches the original lesson until explicit exit', (
    t,
  ) async {
    final lessons = LessonFixture();
    server.keys = [
      {'provider': 'openai', 'hint': '1234'},
    ];
    await start(t, lessons);
    await tap(t, 'My OpenAI key');
    await tap(t, 'Enter a lesson directly');
    await t.enterText(find.byType(TextField), 'private topic');
    await t.pump();
    await t.tap(find.byTooltip('Send request'));
    await t.pumpAndSettle();
    expect(lessons.calls, [
      'start openai',
      'send thread private topic',
      'watch thread',
    ]);
    expect(await server.auth.activeLesson('sam'), lesson);
    expect(
      (await server.auth.storage.readAll()).toString(),
      isNot(contains('private topic')),
    );

    server = Server()..offline = true;
    final restarted = LessonFixture();
    await start(t, restarted);
    expect(server.tokens, 1);
    expect(restarted.calls, ['watch thread']);
    expect(
      t.widget<LessonSession>(find.byType(LessonSession)).provider,
      'openai',
    );
    expect(find.text('private topic'), findsNothing);
    server.offline = false;
    await t.tap(find.byTooltip('Leave lesson'));
    await t.pumpAndSettle();
    expect(await server.auth.activeLesson('sam'), isNull);
    expect((await server.auth.homeVisit('sam'))?.provider, 'openai');
    await start(t, restarted);
    expect(find.byType(LessonSession), findsNothing);
    expect(restarted.calls, ['watch thread']);
  });

  testWidgets('only a verified matching identity may watch', (t) async {
    final lessons = LessonFixture();
    await server.auth.rememberLesson('sam', lesson);
    server.id = 'different-id-same-email';
    await start(t, lessons);
    expect(lessons.calls, isEmpty);
    expect(await server.auth.storage.readAll(), session);
    await server.auth.rememberLesson(server.id, lesson);
    server.expireToken = true;
    await start(t, lessons);
    expect(lessons.calls, isEmpty);
    expect(await server.auth.storage.readAll(), isEmpty);
    expect(find.text('Send code'), findsOneWidget);
  });

  test(
    'another deployment, invalid provider and sign-out discard references',
    () async {
      final auth = server.auth;
      await auth.rememberLesson('sam', lesson);
      final other = Auth(
        auth.client,
        site: auth.site,
        deployment: Uri.https('other.test'),
      );
      expect(await other.activeLesson('sam'), isNull);
      await auth.rememberLesson('sam', (
        threadId: 'thread',
        provider: 'unknown',
        tutorFirst: false,
      ));
      expect(await auth.activeLesson('sam'), isNull);
      await auth.rememberLesson('sam', lesson);
      await auth.signOut();
      expect(await auth.storage.readAll(), isEmpty);
    },
  );

  for (final expired in [true, false]) {
    testWidgets(
      'temporary failure keeps the thread until access is denied (expired=$expired)',
      (t) async {
        final lessons = LessonFixture();
        await server.auth.rememberLesson('sam', lesson);
        await start(t, lessons);
        lessons.feed.addError(AuthFailure.unavailable);
        await t.pumpAndSettle();
        expect(await server.auth.activeLesson('sam'), lesson);
        await tap(t, 'Reconnect');
        lessons.feed.addError(
          expired ? AuthFailure.expired : LessonFailure.inaccessible,
        );
        await t.pumpAndSettle();
        expect(find.byType(LessonSession), findsNothing);
        expect(lessons.calls, ['watch thread', 'watch thread']);
        expect(
          await server.auth.storage.readAll(),
          expired ? isEmpty : session,
        );
      },
    );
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

  testWidgets('unavailable home offers a manual draft with the chosen payer', (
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
      await tap(t, label);
      await tap(t, 'Enter a lesson directly');
      final tokens = server.tokens;
      expect(find.text('Your request'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'Draft');
      expect(server.tokens, tokens);
      await t.tap(find.byTooltip('Leave lesson'));
      await t.pumpAndSettle();
      await tap(t, 'Connections');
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
        await tap(t, 'Enter a lesson directly');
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

  test(
    'removing a key deletes only that provider, and twice is safe',
    () async {
      server.keys = [
        {'provider': 'google', 'hint': '1234'},
        {'provider': 'openai', 'hint': '5678'},
      ];
      final models = ModelConnections(server.auth);
      await models.remove(Provider.google);
      await models.remove(Provider.google);
      expect((await models.load()).keys, {Provider.openai: '5678'});
    },
  );

  testWidgets('removing the last key returns to setup', (t) async {
    server.keys = [
      {'provider': 'openai', 'hint': '5678'},
    ];
    await start(t);
    await tap(t, 'Remove');
    await tap(t, 'Remove key');
    expect(server.keys, isEmpty);
    expect(find.text('Connect a model'), findsOneWidget);
    expect(find.text('Save key'), findsOneWidget);
  });

  group('connection settings', () {
    late List<String> calls;
    setUp(() => calls = []);

    Future<void> show(
      WidgetTester t,
      Connections? connections, {
      bool busy = false,
      bool removable = true,
    }) async {
      await t.pumpWidget(
        MaterialApp(
          home: ConnectionScreen(
            account: 'sam@example.test',
            connections: connections,
            busy: busy,
            save: (provider, key) => calls.add('save ${provider.name} $key'),
            remove: removable
                ? (provider) => calls.add('remove ${provider.name}')
                : null,
            redeem: (_) => calls.add('redeem'),
            keep: (_) => calls.add('keep'),
            retry: () => calls.add('retry'),
            signOut: () => calls.add('sign out'),
            chooseProvider: (name) => calls.add('choose $name'),
          ),
        ),
      );
      if (!busy) await t.pumpAndSettle();
    }

    const saved = Connections(
      logging: true,
      keys: {Provider.google: '1234', Provider.openai: '5678'},
    );

    Future<void> tapNamed(WidgetTester t, String label) async {
      final target = find.bySemanticsLabel(label);
      await t.ensureVisible(target);
      await t.tap(target);
      await t.pumpAndSettle();
    }

    testWidgets('a key is removed only after confirming', (t) async {
      await show(t, saved);
      await tapNamed(t, 'Remove OpenAI key');
      expect(find.text('Remove your OpenAI key?'), findsOneWidget);
      await tap(t, 'Keep key');
      expect(calls, isEmpty);
      await tapNamed(t, 'Remove OpenAI key');
      await tap(t, 'Remove key');
      expect(calls, ['remove openai']);
      await show(t, const Connections(logging: true));
      expect(find.text('Connect a model'), findsOneWidget);
    });

    testWidgets('replacing starts on that provider with an empty field', (
      t,
    ) async {
      await show(t, saved);
      await tapNamed(t, 'Replace OpenAI key');
      expect(
        t.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      await t.enterText(find.byType(TextField), minimumKey);
      await tap(t, 'Replace OpenAI key');
      expect(calls, ['save openai $minimumKey']);
    });

    testWidgets('a shown key is masked again for another provider', (t) async {
      await show(t, const Connections(logging: true));
      bool masked() => t.widget<TextField>(find.byType(TextField)).obscureText;
      expect(masked(), isTrue);
      await t.tap(find.byTooltip('Show key'));
      await t.pump();
      expect(masked(), isFalse);
      await tap(t, 'OpenRouter');
      expect(masked(), isTrue);
    });

    testWidgets('nothing can be pressed while a change is saving', (t) async {
      await show(t, saved, busy: true);
      for (final label in ['My Google key', 'Replace', 'Remove', 'Sign out']) {
        final target = find.text(label).first;
        await t.ensureVisible(target);
        await t.tap(target, warnIfMissed: false);
        await t.pump();
      }
      expect(find.byType(AlertDialog), findsNothing);
      expect(calls, isEmpty);
    });

    testWidgets('removal is not offered without a way to do it', (t) async {
      await show(t, saved, removable: false);
      expect(find.text('Remove'), findsNothing);
      expect(find.text('Replace'), findsNWidgets(2));
    });

    for (final (size, scale) in const [
      (Size(320, 568), 2.0),
      (Size(812, 375), 1.0),
      (Size(900, 600), 2.0),
      (Size(1440, 900), 1.0),
    ]) {
      testWidgets('fits $size at text scale $scale', (t) async {
        t.view
          ..physicalSize = size
          ..devicePixelRatio = 1;
        t.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(t.view.reset);
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        for (final connections in [
          null,
          const Connections(logging: true),
          Connections(
            logging: false,
            keys: saved.keys,
            trial: (
              active: true,
              budget: 10,
              spent: 2,
              endsAt: DateTime(2027, 1, 16),
            ),
          ),
        ]) {
          await show(t, connections);
          expect(t.takeException(), isNull);
          await t.ensureVisible(find.text('Sign out'));
        }
      });
    }
  });
}
