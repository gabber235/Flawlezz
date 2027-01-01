import 'dart:async';
import 'dart:convert';

import 'package:dartvex/dartvex.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:learner/auth.dart';
import 'package:learner/lessons.dart';

Auth fixture(Future<http.Response> Function(http.Request) handler) => Auth(
  MockClient(handler),
  site: Uri.parse('https://example.test'),
  deployment: Uri.parse('https://api.example.test'),
);

class _Handle extends Fake implements AuthHandle {}

class _Socket extends Fake implements ConvexClient {
  _Socket({this.home = false});
  final bool home;
  late AuthTokenFetcher token;
  final queries = <Map<String, dynamic>, StreamController<QueryResult>>{};
  bool closed = false;

  @override
  Future<AuthHandle> setAuthWithRefresh({
    required AuthTokenFetcher fetchToken,
    void Function(bool)? onAuthChange,
  }) async {
    token = fetchToken;
    await fetchToken(forceRefresh: true);
    return _Handle();
  }

  @override
  ConvexSubscription subscribe(
    String name, [
    Map<String, dynamic> args = const {},
  ]) {
    expect(
      name,
      home ? anyOf('home:messages', 'home:next') : 'lessons:messages',
    );
    expect(args['threadId'], 'thread');
    final stream = name == 'home:next'
        ? <String, dynamic>{'kind': 'next'}
        : args['streamArgs'] as Map<String, dynamic>;
    final updates = queries[stream] = StreamController<QueryResult>();
    return ConvexSubscription(
      stream: updates.stream,
      onCancel: () async {
        queries.remove(stream);
        await updates.close();
      },
    );
  }

  StreamController<QueryResult> queryFor(String kind) =>
      queries.entries.singleWhere((entry) => entry.key['kind'] == kind).value;

  @override
  Future<void> close() async {
    expect(queries, isEmpty);
    closed = true;
  }
}

Future<void> flush() => Future<void>.delayed(Duration.zero);

void main() {
  setUp(
    () => FlutterSecureStorage.setMockInitialValues({
      'flawlezz.session.https://example.test': 'session',
    }),
  );

  test(
    'home mutations and both live queries use one authenticated visit',
    () async {
      final socket = _Socket(home: true);
      final writes = <Object>[];
      final auth = fixture((request) async {
        if (request.url.path == '/api/auth/convex/token') {
          return http.Response('{"token":"jwt"}', 200);
        }
        expect(request.url.path, '/api/mutation');
        expect(request.headers['Authorization'], 'Bearer jwt');
        final body = jsonDecode(request.body);
        writes.add([body['path'], body['args']]);
        final value = switch (body['path']) {
          'home:open' => {'threadId': 'thread', 'fresh': true},
          'home:send' => 'message',
          'home:startLesson' => {'threadId': 'lesson'},
          _ => fail('Unexpected mutation'),
        };
        return http.Response(
          jsonEncode({'status': 'success', 'value': value}),
          200,
        );
      });
      final client = Lessons.withClient(auth, (_) => socket);
      final thread = await client.openHome('trial', 'visit1234');
      final plans = <Proposal?>[];
      final rows = <List<Turn>>[];
      final sub = client.watchHome(thread, plans.add).listen(rows.add);
      await flush();
      final next = socket.queryFor('next');
      next.add(QuerySuccess(null));
      socket
          .queryFor('list')
          .add(
            QuerySuccess({
              'page': [
                {
                  'role': 'assistant',
                  'order': 0,
                  'stepOrder': 1,
                  'parts': [
                    {'type': 'text', 'text': 'Hi'},
                  ],
                },
              ],
              'streams': {'messages': []},
            }),
          );
      next.add(
        QuerySuccess({
          'proposalId': 'pick1',
          'pick': {
            'title': 'Plots',
            'why': 'See the spread',
            'minutes': 12.0,
            'scope': 'Two samples',
          },
          'alternatives': [
            {'title': 'Averages', 'why': 'Compare groups'},
          ],
        }),
      );
      await flush();
      expect(rows.single.single.text, 'Hi');
      expect(plans.first, isNull);
      expect(plans.last!.alternatives.single.title, 'Averages');
      expect(plans.last!.scope, 'Two samples');
      await client.sendHome(thread, 'Stats');
      expect(await client.startLesson(thread, plans.last!.id!), 'lesson');
      await sub.cancel();
      expect(socket.closed, isTrue);
      expect(writes, [
        [
          'home:open',
          {'provider': 'trial', 'visitKey': 'visit1234'},
        ],
        [
          'home:send',
          {'threadId': 'thread', 'text': 'Stats'},
        ],
        [
          'home:startLesson',
          {'threadId': 'thread', 'proposalId': 'pick1'},
        ],
      ]);
    },
  );

  test(
    'start on a key or trial and never replay a send after a lost response',
    () async {
      final writes = <Object>[];
      var tokens = 0;
      final lessons = Lessons(
        fixture((request) async {
          if (request.url.path == '/api/auth/convex/token') {
            expect(request.headers['Authorization'], 'Bearer session');
            return http.Response('{"token":"jwt${++tokens}"}', 200);
          }
          expect(request.url.path, '/api/mutation');
          expect(
            request.headers['Authorization'],
            'Bearer jwt${writes.length + 1}',
          );
          final body = jsonDecode(request.body);
          writes.add([body['path'], body['args']]);
          if (body['path'] == 'lessons:send') {
            throw http.ClientException('lost response');
          }
          return http.Response('{"status":"success","value":"thread"}', 200);
        }),
      );
      expect(await lessons.start('openai'), 'thread');
      expect(await lessons.start('trial'), 'thread');
      await expectLater(
        lessons.send(
          'thread',
          'hello',
          pictures: ['one', 'two'],
          materials: ['soil', 'trees'],
        ),
        throwsA(isA<http.ClientException>()),
      );
      expect(writes, [
        [
          'lessons:start',
          {'provider': 'openai'},
        ],
        [
          'lessons:start',
          {'provider': 'trial'},
        ],
        [
          'lessons:send',
          {
            'threadId': 'thread',
            'text': 'hello',
            'pictures': ['one', 'two'],
            'materials': ['soil', 'trees'],
          },
        ],
      ]);
    },
  );

  test(
    'retry asks only for the existing unanswered turn with a fresh token',
    () async {
      final writes = <String>[];
      final client = Lessons(
        fixture((request) async {
          if (request.url.path == '/api/auth/convex/token') {
            return http.Response('{"token":"jwt"}', 200);
          }
          expect(request.url.path, '/api/mutation');
          expect(request.headers['Authorization'], 'Bearer jwt');
          final body = jsonDecode(request.body);
          writes.add(body['path']);
          expect(body['args'], {'threadId': 'original'});
          return http.Response('{"status":"success","value":false}', 200);
        }),
      );
      await client.retryReply('original', home: true);
      await client.retryReply('original', home: false);
      expect(writes, ['home:retry', 'lessons:retry']);
    },
  );

  test('scene calls send exact arguments and check every answer', () async {
    final calls = <Object>[];
    final answers = <Object?>[
      null,
      {'revision': 3.0, 'scene': 'saved'},
      {'revision': 'three', 'scene': 'saved'},
      {'revision': 4, 'conflict': false},
      {'revision': 9, 'conflict': true},
      'message',
    ];
    final client = Lessons(
      fixture((request) async {
        if (request.url.path == '/api/auth/convex/token') {
          return http.Response('{"token":"jwt"}', 200);
        }
        expect(request.headers['Authorization'], 'Bearer jwt');
        final body = jsonDecode(request.body);
        calls.add([request.url.path, body['path'], body['args']]);
        return http.Response(
          jsonEncode({'status': 'success', 'value': answers.removeAt(0)}),
          200,
        );
      }),
    );
    Future<SceneReceipt> save() => client.saveScene(
      'thread',
      expectedRevision: 3,
      operationId: 'operation1',
      scene: 'mine',
    );
    expect(await client.loadScene('thread'), isNull);
    expect(await client.loadScene('thread'), (revision: 3, scene: 'saved'));
    await expectLater(
      client.loadScene('thread'),
      throwsA(AuthFailure.unavailable),
    );
    expect(await save(), (revision: 4, conflict: false));
    expect(await save(), (revision: 9, conflict: true));
    await expectLater(save(), throwsA(AuthFailure.unavailable));
    final load = [
      '/api/query',
      'scenes:load',
      {'threadId': 'thread'},
    ];
    final write = [
      '/api/mutation',
      'scenes:save',
      {
        'threadId': 'thread',
        'expectedRevision': 3,
        'operationId': 'operation1',
        'scene': 'mine',
      },
    ];
    expect(calls, [load, load, load, write, write, write]);
  });

  test('only a deliberate refusal of a scene is final', () async {
    Future<void> save(Map<String, Object> error) =>
        Lessons(
          fixture(
            (request) async => request.url.path == '/api/auth/convex/token'
                ? http.Response('{"token":"jwt"}', 200)
                : http.Response(jsonEncode({'status': 'error', ...error}), 560),
          ),
        ).saveScene(
          'thread',
          expectedRevision: 0,
          operationId: 'operation1',
          scene: 'mine',
        );
    await expectLater(
      save({'errorData': 'A scene is 1 to 262144 bytes'}),
      throwsA(SceneFailure.refused),
    );
    await expectLater(
      save({'errorData': 'This lesson is not yours'}),
      throwsA(LessonFailure.inaccessible),
    );
    await expectLater(
      save({'errorMessage': 'Server Error'}),
      throwsA(AuthFailure.unavailable),
    );
  });

  test(
    'a refused reply reports once and stays out of a recovered transcript',
    () async {
      final socket = _Socket();
      final auth = fixture((_) async => http.Response('{"token":"jwt"}', 200));
      final rows = <List<Turn>>[];
      final errors = <Object>[];
      final subscription = Lessons.withClient(
        auth,
        (_) => socket,
      ).watch('thread').listen(rows.add, onError: errors.add);
      await flush();
      final list = socket.queryFor('list');
      for (final recovered in [false, true]) {
        list.add(
          QuerySuccess({
            'page': [
              if (recovered)
                {
                  'role': 'assistant',
                  'order': 0,
                  'stepOrder': 2,
                  'status': 'success',
                  'parts': [
                    {'type': 'text', 'text': 'Ready'},
                  ],
                },
              {
                'role': 'assistant',
                'order': 0,
                'stepOrder': 1,
                'status': 'failed',
                'parts': [
                  {'type': 'text', 'text': 'internal detail'},
                ],
              },
              {
                'role': 'user',
                'order': 0,
                'stepOrder': 0,
                'parts': [
                  {'type': 'text', 'text': 'Hello'},
                ],
              },
            ],
            'streams': {'messages': []},
          }),
        );
        await flush();
        expect(errors, [ReplyFailure.refused]);
      }
      expect(rows.first.single.text, 'Hello');
      expect(rows.last.map((turn) => turn.text), ['Hello', 'Ready']);
      await subscription.cancel();
    },
  );

  test('only the last turn can fail or be stopped, oldest row first', () async {
    final socket = _Socket();
    final auth = fixture((_) async => http.Response('{"token":"jwt"}', 200));
    final rows = <List<Turn>>[];
    final errors = <Object>[];
    final subscription = Lessons.withClient(
      auth,
      (_) => socket,
    ).watch('thread').listen(rows.add, onError: errors.add);
    await flush();
    Map<String, Object> row(
      String role,
      int order,
      int step,
      String status, [
      String text = '',
    ]) => {
      'role': role,
      'order': order,
      'stepOrder': step,
      'status': status,
      'parts': [
        {'type': 'text', 'text': text},
      ],
    };
    Future<List<Object>> after(
      List<Map> page, {
      int? stopped,
      String? refusal,
    }) async {
      errors.clear();
      socket
          .queryFor('list')
          .add(
            QuerySuccess({
              'page': page,
              'stopped': stopped,
              'refusal': refusal,
              'streams': {'messages': []},
            }),
          );
      await flush();
      return [...errors];
    }

    // As the server sends them.
    final recovered = [
      row('assistant', 0, 1, 'failed'),
      row('assistant', 0, 2, 'success', 'Hello'),
    ];
    final asked = [...recovered, row('user', 1, 0, 'success', 'Why?')];
    expect(await after(recovered), isEmpty);
    expect(await after([...asked, row('assistant', 1, 1, 'failed')]), [
      ReplyFailure.refused,
    ]);
    for (final (named, failure) in [
      ('key', ReplyFailure.key),
      ('outage', ReplyFailure.outage),
      // Only the reasons it knows, not the app's own.
      ('stopped', ReplyFailure.refused),
      ('something newer', ReplyFailure.refused),
    ]) {
      expect(
        await after([
          ...asked,
          row('assistant', 1, 1, 'failed'),
        ], refusal: named),
        [failure],
      );
    }
    // Stopped before a word, while the server still ends the reply and after.
    expect(await after(asked, stopped: 1), [ReplyFailure.stopped]);
    for (final status in ['pending', 'failed']) {
      expect(
        await after([
          ...asked,
          {
            ...row('assistant', 1, 1, status),
            'activity': ['sources'],
          },
        ], stopped: 1),
        [ReplyFailure.stopped],
      );
      expect(rows.last.last.text, 'Why?');
    }
    // Stopped halfway, the words are a reply like any other.
    expect(
      await after([
        ...asked,
        row('assistant', 1, 1, 'failed', 'Because'),
        row('assistant', 1, 2, 'success', 'Because'),
      ], stopped: 1),
      isEmpty,
    );
    expect(rows.last.map((turn) => turn.text), ['Hello', 'Why?', 'Because']);
    // The next message is not stopped by it.
    expect(
      await after([...asked, row('user', 2, 0, 'success', 'And?')], stopped: 1),
      isEmpty,
    );
    await subscription.cancel();
  });

  test('the words of a stopped reply stay until they are saved', () async {
    final socket = _Socket();
    final auth = fixture((_) async => http.Response('{"token":"jwt"}', 200));
    final rows = <List<Turn>>[];
    final errors = <Object>[];
    final sub = Lessons.withClient(
      auth,
      (_) => socket,
    ).watch('thread').listen(rows.add, onError: errors.add);
    addTearDown(sub.cancel);
    await flush();
    final list = socket.queryFor('list');
    Future<void> snapshot({
      bool live = false,
      int? stopped,
      String? saved,
    }) async {
      Map row(String role, int step, String status, String text) => {
        'role': role,
        'order': 0,
        'stepOrder': step,
        'status': status,
        'parts': [
          {'type': 'text', 'text': text},
        ],
      };
      list.add(
        QuerySuccess({
          'page': [
            row('user', 0, 'success', 'Why?'),
            row('assistant', 1, saved == null ? 'pending' : 'failed', ''),
            if (saved != null) row('assistant', 2, 'success', saved),
          ],
          'stopped': stopped,
          'streams': {
            'messages': [
              if (live) {'streamId': 's', 'order': 0, 'stepOrder': 1},
            ],
          },
        }),
      );
      await flush();
    }

    await snapshot(live: true);
    socket
        .queryFor('deltas')
        .add(
          QuerySuccess({
            'streams': {
              'deltas': [
                {
                  'streamId': 's',
                  'start': 0,
                  'end': 1,
                  'parts': [
                    {'type': 'text-delta', 'delta': 'Because'},
                  ],
                },
              ],
            },
          }),
        );
    await flush();
    await snapshot(stopped: 0);
    expect(rows.last.map((t) => t.text), ['Why?', 'Because']);
    expect(rows.last.last.streaming, isFalse);
    await snapshot(stopped: 0, saved: 'Because it');
    expect(rows.last.map((t) => t.text), ['Why?', 'Because it']);
    expect(errors, isEmpty);
  });

  test(
    'replayed snapshots and batches reconcile by order and step, hiding tools',
    () async {
      final socket = _Socket();
      var tokens = 0;
      final auth = fixture(
        (_) async => http.Response('{"token":"jwt${++tokens}"}', 200),
      );
      final turns = <List<Turn>>[];
      final listener = Lessons.withClient(
        auth,
        (_) => socket,
      ).watch('thread').listen(turns.add);
      await flush();
      expect(await socket.token(forceRefresh: true), 'jwt2');
      final list = socket.queryFor('list');
      QuerySuccess snapshot({bool saved = false}) => QuerySuccess({
        'page': [
          {
            'role': 'user',
            'order': 1,
            'stepOrder': 0,
            'parts': [
              {'type': 'text', 'text': 'next'},
            ],
          },
          {
            'role': 'assistant',
            'order': 0,
            'stepOrder': 1,
            'status': saved ? 'success' : 'pending',
            'parts': [
              {'type': 'tool-recall', 'text': 'private'},
              {'type': 'text', 'text': 'Hello!'},
            ],
          },
          {
            'role': 'user',
            'order': 0,
            'stepOrder': 0,
            'parts': [
              {'type': 'text', 'text': 'first'},
            ],
          },
          {
            'role': 'tool',
            'order': 0,
            'stepOrder': 2,
            'parts': [
              {'type': 'text', 'text': 'hidden'},
            ],
          },
        ],
        'streams': {
          'messages': [
            {'streamId': 's', 'order': 0, 'stepOrder': 1},
          ],
        },
      });
      list.add(snapshot());
      await flush();
      expect(turns.single.map((t) => t.text), ['first', 'next']);
      Map delta(int start, String text) => {
        'streamId': 's',
        'start': start,
        'end': start + 1,
        'parts': [
          {'type': 'tool-input-delta', 'delta': 'secret'},
          {'type': 'text-delta', 'delta': text},
        ],
      };
      void batch(List<Map> parts) => socket
          .queryFor('deltas')
          .add(
            QuerySuccess({
              'streams': {'deltas': parts},
            }),
          );
      batch([delta(0, 'Hel')]);
      await flush();
      expect(turns.last[1].streaming, isTrue);
      expect(turns.last[1].text, 'Hel');
      expect(socket.queries.keys.last['cursors'], [
        {'streamId': 's', 'cursor': 1},
      ]);
      list.add(snapshot());
      batch([delta(0, 'Hel'), delta(1, 'lo')]);
      await flush();
      expect(turns.last[1].text, 'Hello');
      list.add(snapshot(saved: true));
      list.add(snapshot(saved: true));
      await flush();
      expect(turns.length, 4);
      expect(turns.last.map((t) => t.text), ['first', 'Hello!', 'next']);
      expect(turns.last[1].speaker, Speaker.tutor);
      expect(turns.last[1].streaming, isFalse);
      expect(socket.queries.length, 1);
      await listener.cancel();
      expect(socket.closed, isTrue);
    },
  );

  test(
    'activity stays private and questions replace their text fallback',
    () async {
      final socket = _Socket();
      final auth = fixture((_) async => http.Response('{"token":"jwt"}', 200));
      final snapshots = <List<Turn>>[];
      final sub = Lessons.withClient(
        auth,
        (_) => socket,
      ).watch('thread').listen(snapshots.add);
      addTearDown(sub.cancel);
      await flush();
      final list = socket.queryFor('list');
      void snapshot(Map<String, Object> row) => list.add(
        QuerySuccess({
          'page': [
            {
              'role': 'assistant',
              'order': 1,
              'stepOrder': 1,
              'parts': [
                {'type': 'text', 'text': 'How many? (m)'},
              ],
              ...row,
            },
          ],
          'streams': {'messages': []},
        }),
      );
      snapshot({
        'status': 'pending',
        'activity': ['recalling', 'private details'],
      });
      await flush();
      expect(snapshots.last.single.activity, 'Looking back at your notes…');
      expect(snapshots.last.single.streaming, isTrue);
      expect(snapshots.last.single.text, isEmpty);
      for (var n = 0; n < 2; n++) {
        snapshot({
          'status': 'success',
          'text': '',
          'question': {'kind': 'number', 'prompt': 'How many?', 'unit': 'm'},
        });
      }
      await flush();
      expect(snapshots, hasLength(2));
      final turn = snapshots.last.single;
      expect(turn.text, isEmpty);
      expect(turn.streaming, isFalse);
      expect(turn.question?.prompt, 'How many?');
      expect(turn.question?.unit, 'm');
      final drawing = {
        'kind': 'diagram',
        'title': 'Incline',
        'description': 'A ramp slopes up to the right.',
        'prompt': 'Where would you draw the normal?',
        'lines': [
          {'x1': 40, 'y1': 250, 'x2': 540, 'y2': 80},
        ],
        'labels': [
          {'x': 260, 'y': 115, 'text': 'ramp'},
        ],
      };
      for (var n = 0; n < 2; n++) {
        snapshot({'status': 'success', 'text': '', 'question': drawing});
      }
      await flush();
      expect(snapshots, hasLength(3));
      expect(
        snapshots.last.single.question?.diagram?.labels.values.single,
        'ramp',
      );
      snapshot({
        'status': 'success',
        'text': '',
        'question': {
          ...drawing,
          'lines': [
            {'x1': 0, 'y1': 0, 'x2': 601, 'y2': 2},
          ],
        },
      });
      await flush();
      expect(snapshots.last.single.question, isNull);
      expect(snapshots.last.single.text, 'How many? (m)');
      snapshot({
        'status': 'success',
        'text': '',
        'question': {'kind': 'unknown'},
      });
      await flush();
      expect(snapshots.last.single.text, 'How many? (m)');
      expect(snapshots.last.single.question, isNull);
    },
  );

  test(
    'account switch cancels live queries and waits for pending refresh',
    () async {
      final socket = _Socket();
      final pending = Completer<http.Response>();
      var calls = 0;
      final auth = fixture(
        (_) async => ++calls == 1
            ? http.Response('{"token":"first"}', 200)
            : pending.future,
      );
      final listener = Lessons.withClient(
        auth,
        (_) => socket,
      ).watch('thread').listen((_) {});
      await flush();
      socket
          .queryFor('list')
          .add(
            const QuerySuccess({
              'page': [],
              'streams': {
                'messages': [
                  {'streamId': 's', 'order': 0, 'stepOrder': 1},
                ],
              },
            }),
          );
      await flush();
      expect(socket.queries.length, 2);
      final refresh = socket.token(forceRefresh: true);
      await flush();
      var cancelled = false;
      final done = listener.cancel().then((_) => cancelled = true);
      await flush();
      expect(socket.closed, isTrue);
      expect(cancelled, isFalse);
      pending.complete(http.Response('{"token":"second"}', 200));
      await refresh;
      await done;
      expect(await socket.token(forceRefresh: true), isNull);
      expect(calls, 2);
    },
  );

  test(
    'missing or foreign thread is terminal, distinct from offline',
    () async {
      final socket = _Socket();
      final auth = fixture((_) async => http.Response('{"token":"jwt"}', 200));
      final turns = Lessons.withClient(auth, (_) => socket).watch('thread');
      final done = expectLater(
        turns,
        emitsInOrder([emitsError(LessonFailure.inaccessible), emitsDone]),
      );
      await flush();
      socket
          .queryFor('list')
          .add(const QueryError('private', data: 'This lesson is not yours'));
      await done;
      expect(socket.closed, isTrue);
    },
  );

  test('expired session ends the feed before any query is sent', () async {
    final socket = _Socket();
    final auth = fixture((_) async => http.Response('{}', 401));
    final turns = Lessons.withClient(auth, (_) => socket).watch('thread');
    await expectLater(
      turns,
      emitsInOrder([emitsError(AuthFailure.expired), emitsDone]),
    );
    expect(socket.closed, isTrue);
  });
}
