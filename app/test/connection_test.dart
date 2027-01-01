import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:learner/auth.dart';
import 'package:learner/connections.dart';
import 'package:learner/credits.dart';
import 'package:learner/main.dart';
import 'package:learner/lessons.dart';
import 'package:learner/lesson_session.dart';
import 'package:learner_ui/history.dart';
import 'package:learner_ui/connection.dart';
import 'package:material_ui/material_ui.dart';

import 'connection_pump.dart';
import 'voice_fake.dart';

const session = {'flawlezz.session.https://example.test': 'session'};
const minimumKey = 'test1234';

class LessonFixture extends Fake with SilentLessons implements Lessons {
  @override
  Future<SavedDrawings?> loadDrawings(String threadId) async => null;

  @override
  Future<SceneReceipt> saveDrawings(
    String threadId, {
    required int expectedRevision,
    required String book,
  }) async => (revision: expectedRevision + 1, conflict: false);

  @override
  Future<RecentLesson?> newest() async => null;

  final calls = <String>[];
  @override
  Future<String> openHome(String provider, String visitKey) async =>
      throw AuthFailure.unavailable;
  late StreamController<List<Turn>> feed;

  @override
  Future<void> finish(String threadId) async => calls.add('finish $threadId');

  @override
  Future<String> start(String provider) async {
    calls.add('start $provider');
    return 'thread';
  }

  @override
  Future<void> send(
    String threadId,
    String text, {
    List<String> pictures = const [],
    List<String> materials = const [],
    List<String> recordings = const [],
  }) async {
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

  /// Holds back the list of connections.
  Completer<void>? loading;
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
        await loading?.future;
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
        if (args['code'] == 'FLZ-ABCD-EFGH-JKMN') {
          return error('That invite code does not work', 560);
        }
        expect(args, {'code': 'FLZ-7K3M-QW9P-XT4R'});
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
    await t.pumpThroughConnection();
  }

  Future<void> tap(WidgetTester t, String label) async {
    await t.pump();
    final target = find.text(label).last;
    await t.ensureVisible(target);
    await t.tap(target);
    await t.pumpThroughConnection();
  }

  const lesson = (
    threadId: 'thread',
    provider: 'openai',
    tutorFirst: false,
    title: null,
  );

  testWidgets('restart only watches the original lesson until explicit exit', (
    t,
  ) async {
    final lessons = LessonFixture();
    server.keys = [
      {'provider': 'openai', 'hint': '1234'},
    ];
    await start(t, lessons);
    await tap(t, 'Start without a plan');
    await t.enterText(find.byType(TextField), 'private topic');
    await t.pump();
    await t.tap(find.byTooltip('Send message'));
    await t.pumpThroughConnection();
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
    await t.pumpThroughConnection();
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
        title: null,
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
        await t.pumpThroughConnection();
        expect(await server.auth.activeLesson('sam'), lesson);
        await tap(t, 'Reconnect');
        lessons.feed.addError(
          expired ? AuthFailure.expired : LessonFailure.inaccessible,
        );
        await t.pumpThroughConnection();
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
      expect(find.text('Google key ending in 1234'), findsOneWidget);
      expect(await server.auth.storage.readAll(), session);
      await start(t);
      expect(find.byType(ConnectionScreen), findsNothing);
      await t.openConnections();
      expect(find.text('In this chat'), findsOneWidget);
      expect(
        t.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isFalse,
      );
      await tap(t, 'Add a connection');
      expect(find.text('Sign out'), findsNothing);
      expect(
        t.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      await tap(t, 'Cancel');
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
      expect(find.text('You’ve used all your trial credit.'), findsOneWidget);
      await t.enterText(find.byType(TextField), minimumKey);
      await tap(t, 'Invite');
      expect(
        t.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      await t.enterText(find.byType(TextField), 'FLZ-ABCD-EFGH-JKMN');
      await tap(t, 'Redeem invite');
      expect(find.textContaining('Check the invite'), findsOneWidget);
      expect(find.textContaining('private details'), findsNothing);
      server.offline = true;
      await t.enterText(find.byType(TextField), 'FLZ-7K3M-QW9P-XT4R');
      await tap(t, 'Redeem invite');
      server.offline = false;
      await tap(t, 'Try again');
      expect(server.redemptions, 2);
      expect(find.text('\$7.50 left of \$10.00'), findsOneWidget);
      await start(t);
      expect(find.byType(ConnectionScreen), findsNothing);
      await t.openConnections();
      expect(find.text('In this chat'), findsOneWidget);
    },
  );

  testWidgets('a spent weekly allowance refreshes without a second invite', (
    t,
  ) async {
    final end = DateTime.now().add(const Duration(days: 3));
    server.trial = {
      'renewal': 'weekly',
      'budgetUsd': 5,
      'spentUsd': 5.01,
      'active': false,
      'endsAt': end.millisecondsSinceEpoch,
    };
    await start(t);
    expect(find.text('Invite'), findsNothing);
    expect(find.text(r'$0.00 left of $5.00'), findsOneWidget);
    expect(find.textContaining('Refills on'), findsOneWidget);
    expect(find.text('Use my own key'), findsOneWidget);
    await tap(t, 'Use my own key');
    expect(find.text('Invite'), findsNothing);
    await tap(t, 'Cancel');
    server.trial!.addAll({
      'active': true,
      'spentUsd': 0,
      'endsAt': end.add(const Duration(days: 7)).millisecondsSinceEpoch,
    });
    await tap(t, 'Refresh balance');
    expect(find.text(r'$5.00 left of $5.00'), findsOneWidget);
    expect(find.text('Weekly credit'), findsOneWidget);
    expect(server.redemptions, 0);
    server.trial!.addAll({'active': false, 'ended': true});
    await tap(t, 'Refresh balance');
    expect(find.text('Your weekly credit has ended.'), findsOneWidget);
    expect(find.textContaining('Refills on'), findsNothing);
    expect(find.text('Invite'), findsOneWidget);
  });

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
    for (final label in ['Trial', 'My OpenAI key']) {
      if (label == 'Trial') {
        await tap(t, label);
      } else {
        await tap(t, 'Use in a new chat');
        await tap(t, 'Start new chat');
      }
      await tap(t, 'Start without a plan');
      final tokens = server.tokens;
      expect(find.text('Your message'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'Draft');
      expect(server.tokens, tokens);
      await t.tap(find.byTooltip('Leave lesson'));
      await t.pumpThroughConnection();
      await t.openConnections();
      expect(find.text('In this chat'), findsOneWidget);
      expect(find.text('Draft'), findsNothing);
    }
  });

  for (final (error, message) in [
    ('Your trial has ended', 'Your trial has ended.'),
    ('Your trial budget is used up', 'You’ve used all your trial credit.'),
    (
      'Your weekly allowance is used up',
      'You’ve used this week’s credit. Check Connections for your next refill.',
    ),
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
        await tap(t, key ? 'My OpenAI key' : 'Trial');
        await tap(t, 'Start without a plan');
        await t.enterText(find.byType(TextField), 'Study trees');
        await t.pump();
        await t.tap(find.byTooltip('Send message'));
        await t.pumpThroughConnection();
        expect(find.text(message), findsOneWidget);
        expect(find.text('Study trees'), findsOneWidget);
        expect(find.byTooltip('Send message'), findsNothing);
        expect(find.text('Reconnect'), findsNothing);
        if (server.starts.length == 1 && error == 'You have no trial') {
          await tap(t, 'Choose a connection');
          await tap(t, 'Back to tutor');
          expect(find.text('Choose a connection'), findsNothing);
          expect(find.text('Write a message…'), findsOneWidget);
          expect(find.text('Study trees'), findsNothing);
          return;
        }
        await tap(t, 'Choose a connection');
        await tap(t, key ? 'Trial' : 'My OpenAI key');
        expect(find.text('Study trees'), findsOneWidget);
        expect(find.byTooltip('Send message'), findsOneWidget);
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
    await t.openConnections();
    await tap(t, 'Remove');
    await tap(t, 'Remove key');
    expect(server.keys, isEmpty);
    expect(find.text('Set up your tutor'), findsOneWidget);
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
      ConnectionPurpose purpose = ConnectionPurpose.setup,
      String? current,
    }) async {
      await t.pumpWidget(
        MaterialApp(
          home: ConnectionScreen(
            account: 'sam@example.test',
            purpose: purpose,
            current: current,
            back: purpose == ConnectionPurpose.manage && !busy
                ? () => calls.add('back')
                : null,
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
      if (!busy) await t.pumpThroughConnection();
    }

    const saved = Connections(
      logging: true,
      keys: {Provider.google: '1234', Provider.openai: '5678'},
    );

    Future<void> tapNamed(WidgetTester t, String label) async {
      final target = find.bySemanticsLabel(label);
      await t.ensureVisible(target);
      await t.tap(target);
      await t.pumpThroughConnection();
    }

    bool enabled(WidgetTester t, String label) =>
        t
            .widget<FilledButton>(find.widgetWithText(FilledButton, label))
            .onPressed !=
        null;

    testWidgets(
      'a key must match the server limits before Save or Enter works',
      (t) async {
        await show(t, const Connections(logging: false));
        final field = find.byType(TextField);
        expect(enabled(t, 'Save key'), isFalse);
        for (final value in ['  ', 'short', 'bad key here', 'a' * 513]) {
          await t.enterText(field, value);
          await t.pump();
          expect(enabled(t, 'Save key'), isFalse);
          await t.testTextInput.receiveAction(TextInputAction.done);
          await t.pump();
          expect(calls, isEmpty);
        }
        await t.enterText(field, 'k' * 512);
        await t.pump();
        expect(enabled(t, 'Save key'), isTrue);
        await tap(t, 'Google');
        expect(enabled(t, 'Save key'), isFalse);
        await t.enterText(field, ' $minimumKey ');
        await t.pump();
        expect(enabled(t, 'Save key'), isTrue);
        await t.testTextInput.receiveAction(TextInputAction.done);
        await t.pump();
        expect(calls, ['save google $minimumKey']);
        expect(enabled(t, 'Save key'), isFalse);
      },
    );

    testWidgets('invites accept spaces and lowercase only when complete', (
      t,
    ) async {
      await show(t, const Connections(logging: true));
      await tap(t, 'Invite');
      final field = find.byType(TextField);
      expect(enabled(t, 'Redeem invite'), isFalse);
      for (final code in ['FLZ-7K3M', 'FLZ-7K3M-QW9P-XT40', minimumKey]) {
        await t.enterText(field, code);
        await t.pump();
        expect(enabled(t, 'Redeem invite'), isFalse);
      }
      await t.enterText(field, 'flz 7k3m qw9p xt4r');
      await t.pump();
      expect(enabled(t, 'Redeem invite'), isTrue);
      await tap(t, 'Redeem invite');
      expect(calls, ['redeem']);
      expect(enabled(t, 'Redeem invite'), isFalse);
    });

    testWidgets(
      'the thumb slides in place and the forms move in opposite directions',
      (t) async {
        t.view
          ..physicalSize = const Size(1440, 900)
          ..devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await show(t, const Connections(logging: true));
        final thumb = find.byKey(const ValueKey('connection-thumb'));
        final start = t.getCenter(thumb);
        final provider = t.getCenter(find.text('Anthropic'));
        await t.tap(find.text('Invite'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 170));
        final middle = t.getCenter(thumb);
        expect(middle.dy, start.dy);
        expect(middle.dx, greaterThan(start.dx));
        expect(t.getCenter(find.text('Anthropic')).dx, lessThan(provider.dx));
        final arriving = t.getCenter(find.text('Redeem invite'));
        await t.pumpThroughConnection();
        expect(t.getCenter(thumb).dx, greaterThan(middle.dx));
        expect(t.getCenter(thumb).dy, start.dy);
        expect(
          t.getCenter(find.text('Redeem invite')).dx,
          lessThan(arriving.dx),
        );
        expect(find.byType(TextField), findsOneWidget);
        await t.tap(find.text('My key'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 80));
        await t.tap(find.text('Invite'));
        await t.pumpThroughConnection();
        expect(find.byType(TextField), findsOneWidget);
        expect(enabled(t, 'Redeem invite'), isFalse);
        expect(calls, isEmpty);
      },
    );

    testWidgets('the desk still animates after the opening flight', (t) async {
      await show(t, const Connections(logging: true));
      await t.pump(const Duration(seconds: 4));
      expect(t.hasRunningAnimations, isTrue);
      await t.pump(const Duration(seconds: 12));
      expect(t.hasRunningAnimations, isTrue);
      await t.pumpWidget(const SizedBox());
      expect(t.hasRunningAnimations, isFalse);
    });

    for (final reduced in [false, true]) {
      testWidgets(
        'invite welcome waits for confirmation and an explicit choice (reduced motion: $reduced)',
        (t) async {
          t.view
            ..physicalSize = reduced
                ? const Size(320, 568)
                : const Size(1440, 900)
            ..devicePixelRatio = 1;
          addTearDown(t.view.reset);
          if (reduced) {
            t.platformDispatcher.accessibilityFeaturesTestValue =
                const FakeAccessibilityFeatures(disableAnimations: true);
            t.platformDispatcher.textScaleFactorTestValue = 2;
            addTearDown(
              t.platformDispatcher.clearAccessibilityFeaturesTestValue,
            );
            addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
          }
          const empty = Connections(logging: false);
          await show(t, empty);
          await tap(t, 'Invite');
          await t.enterText(find.byType(TextField), 'FLZ-7K3M-QW9P-XT4R');
          await tap(t, 'Redeem invite');
          await show(t, empty, busy: true);
          expect(find.text('Invite accepted'), findsNothing);
          final active = Connections(
            logging: false,
            trial: Trial(
              active: true,
              budget: 3,
              spent: .25,
              endsAt: DateTime(2027, 1, 16),
            ),
          );
          await show(t, active, busy: true);
          expect(calls, ['redeem']);
          await show(t, active);
          await t.pump(const Duration(seconds: 2));
          expect(find.text('Invite accepted'), findsOneWidget);
          expect(find.textContaining('\$2.75 in study credit'), findsOneWidget);
          expect(find.text('Sign out'), findsNothing);
          expect(find.byType(SwitchListTile), findsNothing);
          expect(calls, ['redeem']);
          if (reduced) {
            expect(t.hasRunningAnimations, isFalse);
            await tap(t, 'Meet your tutor');
            expect(calls, ['redeem', 'choose trial']);
          } else {
            await tap(t, 'Connection settings');
            expect(find.text('Sign out'), findsOneWidget);
            expect(
              t.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
              isFalse,
            );
            expect(calls, ['redeem']);
          }
        },
      );
    }

    testWidgets(
      'weekly welcome shows the refill and requests one read at the boundary',
      (t) async {
        await show(t, const Connections(logging: false));
        await tap(t, 'Invite');
        await t.enterText(find.byType(TextField), 'FLZ-7K3M-QW9P-XT4R');
        await tap(t, 'Redeem invite');
        await show(
          t,
          Connections(
            logging: false,
            trial: Trial(
              weekly: true,
              active: true,
              budget: 5,
              spent: 0,
              endsAt: DateTime.now().add(const Duration(minutes: 2)),
            ),
          ),
        );
        expect(find.text('Weekly credit'), findsOneWidget);
        expect(find.textContaining(r'$5.00 left this week.'), findsOneWidget);
        expect(find.textContaining('Unused credit expires.'), findsOneWidget);
        expect(calls, ['redeem']);
        await t.pump(const Duration(minutes: 3));
        await t.pump(const Duration(days: 8));
        expect(calls, ['redeem', 'retry']);
      },
    );

    testWidgets('reduced motion goes straight to the new form', (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await show(t, const Connections(logging: true));
      await t.ensureVisible(find.text('Invite'));
      await t.tap(find.text('Invite'));
      await t.pump();
      await t.pump();
      expect(find.text('Save key'), findsNothing);
      expect(find.text('Redeem invite'), findsOneWidget);
      final thumb = find.byKey(const ValueKey('connection-thumb'));
      final atRest = t.getCenter(thumb);
      expect(atRest.dx, greaterThan(t.getCenter(find.text('My key')).dx));
      await t.pump(const Duration(milliseconds: 350));
      expect(t.getCenter(thumb), atRest);
      expect(t.hasRunningAnimations, isFalse);
    });

    testWidgets('settings only leave the chat through a named action', (
      t,
    ) async {
      await show(
        t,
        saved,
        purpose: ConnectionPurpose.manage,
        current: 'google',
      );
      expect(find.text('Set up your tutor'), findsNothing);
      expect(find.text('In this chat'), findsOneWidget);
      await tap(t, 'My OpenAI key');
      expect(calls, isEmpty);
      expect(find.text('Use in a new chat'), findsOneWidget);
      await tap(t, 'Use in a new chat');
      await tap(t, 'Back to tutor');
      expect(calls, ['choose openai', 'back']);
    });

    testWidgets('system back leaves settings, but never mid change', (t) async {
      Future<void> settings({required bool busy}) => show(
        t,
        saved,
        busy: busy,
        purpose: ConnectionPurpose.manage,
        current: 'google',
      );
      await settings(busy: true);
      // True means the app handled it. False would close the app.
      expect(await t.binding.handlePopRoute(), isTrue);
      expect(calls, isEmpty);
      await settings(busy: false);
      expect(await t.binding.handlePopRoute(), isTrue);
      expect(calls, ['back']);
    });

    testWidgets('replacing a key in settings returns to the list', (t) async {
      Future<void> settings(Connections data, {bool busy = false}) => show(
        t,
        data,
        busy: busy,
        purpose: ConnectionPurpose.manage,
        current: 'google',
      );
      await settings(saved);
      await tapNamed(t, 'Replace OpenAI key');
      expect(find.text('Replace your OpenAI key'), findsOneWidget);
      expect(find.text('Anthropic'), findsNothing);
      expect(find.text('Sign out'), findsNothing);
      expect(find.text('Back to tutor'), findsOneWidget);
      await t.enterText(find.byType(TextField), minimumKey);
      await tap(t, 'Replace OpenAI key');
      expect(calls, ['save openai $minimumKey']);
      await settings(saved, busy: true);
      await settings(
        const Connections(
          logging: true,
          keys: {Provider.google: '1234', Provider.openai: '1234'},
        ),
      );
      expect(find.text('Your OpenAI key is saved.'), findsOneWidget);
      expect(find.text('Invite accepted'), findsNothing);
      expect(find.byType(TextField), findsNothing);
    });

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
      expect(find.text('Set up your tutor'), findsOneWidget);
    });

    testWidgets('replacing starts on that provider with an empty field', (
      t,
    ) async {
      await show(t, saved);
      await tapNamed(t, 'Replace OpenAI key');
      expect(enabled(t, 'Replace OpenAI key'), isFalse);
      expect(
        t.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      await t.enterText(find.byType(TextField), minimumKey);
      await tap(t, 'Replace OpenAI key');
      expect(calls, ['save openai $minimumKey']);
    });

    testWidgets('the key page opens, or is copied without a browser', (
      t,
    ) async {
      final opened = <String>[], copied = <String>[];
      var browser = true;
      t.binding.defaultBinaryMessenger
        ..setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/url_launcher'),
          (call) async {
            opened.add((call.arguments as Map)['url'] as String);
            return browser;
          },
        )
        ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text'] as String);
          }
          return null;
        });
      await show(t, const Connections(logging: true));
      final page = 'https://${Provider.anthropic.keyPage}';
      final link = find.textContaining('Create a key at', findRichText: true);
      await t.ensureVisible(link.first);
      await t.pump();
      Future<void> press() async {
        await t.tap(link.first);
        for (var i = 0; i < 4; i++) {
          await t.pump();
        }
      }

      await press();
      expect(opened, [page]);
      expect(copied, isEmpty);
      browser = false;
      await press();
      expect(copied, [page]);
      expect(find.text('Link copied'), findsOneWidget);
    });

    testWidgets('a shown key is masked again for another provider', (t) async {
      await show(t, const Connections(logging: true));
      bool masked() => t.widget<TextField>(find.byType(TextField)).obscureText;
      expect(masked(), isTrue);
      await t.ensureVisible(find.byTooltip('Show key'));
      await t.tap(find.byTooltip('Show key'));
      await t.pump();
      expect(masked(), isFalse);
      await tap(t, 'OpenRouter');
      expect(masked(), isTrue);
    });

    testWidgets('credits the speech model with the licenses', (t) async {
      addCredits();
      addTearDown(LicenseRegistry.reset);
      await show(t, saved);
      await t.ensureVisible(find.text('Licenses'));
      await tap(t, 'Licenses');
      await t.runAsync(() => Future<void>.delayed(Duration.zero));
      await t.pumpAndSettle();
      await tap(t, 'Fluid Speech Pro');
      expect(find.textContaining('by FluidVoice'), findsOneWidget);
      expect(find.textContaining('CC BY 4.0'), findsOneWidget);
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

    testWidgets('one connection opens the tutor by name', (t) async {
      const alone = Connections(logging: true, keys: {Provider.google: '1234'});
      await show(t, alone);
      expect(find.byIcon(Icons.arrow_forward_rounded), findsNothing);
      expect(find.textContaining('you’ll be charged'), findsOneWidget);
      await tap(t, 'Open tutor');
      expect(calls, ['choose google']);

      await show(t, saved);
      expect(find.text('Open tutor'), findsNothing);
      expect(find.byIcon(Icons.arrow_forward_rounded), findsNWidgets(2));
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
            trial: Trial(
              active: true,
              budget: 10,
              spent: 2,
              endsAt: DateTime(2027, 1, 16),
            ),
          ),
        ]) {
          for (final purpose in ConnectionPurpose.values) {
            await show(t, connections, purpose: purpose, current: 'trial');
            expect(t.takeException(), isNull);
            await t.ensureVisible(find.text('Sign out'));
          }
        }
      });
    }
  });
}
