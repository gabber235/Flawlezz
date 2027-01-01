import 'dart:async';
import 'dart:convert';

import 'package:dartvex/dartvex.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:learner_ui/connection.dart' show Provider;
import 'package:learner_ui/conversation.dart';
import 'package:learner_ui/history.dart';
import 'package:learner_ui/picture.dart' show PictureFailure, Upload;
import 'package:learner_ui/source.dart';
import 'package:learner_ui/voice.dart';
import 'package:learner_ui/question.dart';

import 'auth.dart';
import 'documents.dart';

export 'package:learner_ui/conversation.dart';

/// One saved scene. Its text belongs to the app and is opaque to the server.
typedef SceneCheckpoint = ({int revision, String scene});

/// The drawings of a lesson as the app wrote them, opaque to the server.
typedef SavedDrawings = ({int revision, String book});

/// On a conflict nothing was saved and [revision] is the newest one there is.
typedef SceneReceipt = ({int revision, bool conflict});

typedef LessonPage = ({List<RecentLesson> lessons, String? next});

enum ReplyFailure implements Exception {
  refused,

  /// The learner stopped the reply before it had any words.
  stopped,

  // What the provider of the model had against it, as the server names it.
  key,
  credit,
  model,
  busy,
  outage;

  static const _named = [key, credit, model, busy, outage];

  static ReplyFailure of(Object? refusal) =>
      _named.where((kind) => kind.name == refusal).firstOrNull ?? refused;

  /// The learner can solve it with another key or connection.
  bool get fixable => this == key || this == credit || this == model;

  /// What to tell the learner, whose lessons [provider] answers.
  String notice(String provider) {
    final name =
        Provider.values.asNameMap()[provider]?.label ??
        'Your tutor’s AI provider';
    return switch (this) {
      refused =>
        'Your tutor hasn’t replied. You can try again without resending your message.',
      stopped => 'You stopped this reply.',
      key => '$name didn’t accept your API key.',
      credit => 'Your $name account has no credit left.',
      model =>
        'Your $name API key doesn’t have access to the model your tutor needs.',
      busy => '$name is receiving too many requests. Try again in a moment.',
      outage => '$name is temporarily unavailable. Try again later.',
    };
  }
}

/// The learner pressed Stop and the tutor did not hear it.
const stillWriting = 'The reply is still going. Try Stop again.';

class Lessons {
  Lessons(Auth auth) : this.withClient(auth, ConvexClient.new);

  @visibleForTesting
  Lessons.withClient(this._auth, this._connect);

  final ConvexClient Function(String) _connect;

  final Auth _auth;

  /// The lesson the learner was last in and has not finished, looking no
  /// further back than one page of History.
  Future<RecentLesson?> newest() async =>
      (await list(null)).lessons.where((l) => !l.finished).firstOrNull;

  /// Marks the lesson as finished. Repeating it is harmless.
  Future<void> finish(String threadId) async {
    final client = Convex(_auth, await _auth.jwt());
    await client.mutation('lessons:finish', {'threadId': threadId});
  }

  /// Deletes a lesson for good. Doing it again does nothing.
  Future<void> remove(String threadId) async {
    final client = Convex(_auth, await _auth.jwt());
    await client.mutation('lessons:remove', {'threadId': threadId});
  }

  /// Gives a lesson another name.
  Future<void> rename(String threadId, String name) async {
    final client = Convex(_auth, await _auth.jwt());
    await client.mutation('lessons:rename', {
      'threadId': threadId,
      'name': name,
    });
  }

  /// The lessons whose name matches [words], best first.
  Future<List<RecentLesson>> search(String words) async {
    final client = Convex(_auth, await _auth.jwt());
    return switch (await client.query('lessons:search', {'text': words})) {
      final List rows => rows.map(_recent).toList(),
      _ => throw AuthFailure.unavailable,
    };
  }

  Future<LessonPage> list(String? cursor) async {
    final client = Convex(_auth, await _auth.jwt());
    final result = await client.query('lessons:list', {
      'paginationOpts': {'numItems': 20, 'cursor': cursor},
    });
    if (result case {
      'page': List rows,
      'isDone': bool done,
      'continueCursor': String next,
    }) {
      return (lessons: rows.map(_recent).toList(), next: done ? null : next);
    }
    throw AuthFailure.unavailable;
  }

  static RecentLesson _recent(Object? row) => switch (row) {
    {
      'threadId': String id,
      'provider': String provider,
      'lastActivityAt': num time,
      'preview': String? preview,
    }
        when id.trim().isNotEmpty &&
            (provider == 'trial' ||
                Provider.values.asNameMap().containsKey(provider)) &&
            time.abs() <= 8640000000000000 =>
      (
        threadId: id,
        provider: provider,
        lastActivityAt: DateTime.fromMillisecondsSinceEpoch(time.toInt()),
        preview: preview,
        finished: (row as Map)['finished'] == true,
      ),
    _ => throw AuthFailure.unavailable,
  };

  Future<String> openHome(String provider, String visitKey) =>
      _thread('home:open', {'provider': provider, 'visitKey': visitKey});

  Future<String> startLesson(String threadId, String proposalId) => _thread(
    'home:startLesson',
    {'threadId': threadId, 'proposalId': proposalId},
  );

  Future<String> _thread(String path, Map<String, Object> args) async {
    final client = Convex(_auth, await _auth.jwt());
    if (await client.mutation(path, args) case {
      'threadId': String id,
    } when id.isNotEmpty) {
      return id;
    }
    throw AuthFailure.unavailable;
  }

  /// Only called by an explicit retry. The server checks whether the saved
  /// prompt still needs a reply, including while another client is answering.
  Future<void> retryReply(String threadId, {required bool home}) async {
    final client = Convex(_auth, await _auth.jwt());
    final result = await client.mutation(
      home ? 'home:retry' : 'lessons:retry',
      {'threadId': threadId},
    );
    if (result is! bool) throw AuthFailure.unavailable;
  }

  /// What was already written stays. A reply that just finished is left alone.
  /// Stops the reply to the turn at [order], and no later one.
  Future<void> stopReply(
    String threadId, {
    required bool home,
    required int order,
  }) async {
    final client = Convex(_auth, await _auth.jwt());
    await client.mutation(home ? 'home:stop' : 'lessons:stop', {
      'threadId': threadId,
      'order': order,
    });
  }

  Future<void> sendHome(
    String threadId,
    String text, {
    List<String> pictures = const [],
    List<String> materials = const [],
    List<String> recordings = const [],
  }) async {
    await _mutation('home:send', {
      'threadId': threadId,
      'text': text,
      if (pictures.isNotEmpty) 'pictures': pictures,
      if (materials.isNotEmpty) 'materials': materials,
      if (recordings.isNotEmpty) 'recordings': recordings,
    });
  }

  /// Hands over a JPEG and returns how to send it. An upload makes one
  /// message, however often it is sent.
  Future<Upload> upload(Uint8List picture) async {
    try {
      final response = await _hand(
        '/pictures',
        picture,
        'image/jpeg',
        const Duration(seconds: 60),
      );
      if (response.statusCode == 429) throw PictureFailure.tooMany;
      if (jsonDecode(response.body) case {
        'picture': final String name,
        'url': final String url,
      } when response.statusCode == 200 && name.isNotEmpty) {
        return (name: name, url: url);
      }
    } on Exception catch (error) {
      if (error == AuthFailure.expired || error is PictureFailure) rethrow;
    }
    throw PictureFailure.offline;
  }

  /// Keeps a document in the Library, to send it along. The same [key] keeps
  /// it once.
  Future<SavedSource> keep(SourceFile file, String key) =>
      keepDocument(_auth, file, key);

  Future<http.Response> _hand(
    String path,
    Uint8List bytes,
    String type,
    Duration patience,
  ) async {
    Future<http.Response> post({bool fresh = false}) async {
      final request = http.Request('POST', _auth.site.resolve(path))
        ..followRedirects = false
        ..headers['Content-Type'] = type
        ..headers['Authorization'] = 'Bearer ${await _auth.jwt(fresh: fresh)}'
        ..bodyBytes = bytes;
      return _auth.client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(patience);
    }

    final response = await post();
    if (response.statusCode != 401) return response;
    // The token can be too old while the session is still good.
    final again = await post(fresh: true);
    return again.statusCode == 401 ? _auth.expire() : again;
  }

  /// Finds out what happens to the learner's voice when [payer] answers. Until
  /// that is known the tutor gets the words alone.
  Future<void> planVoice(SpokenAnswer answer, String payer) async {
    if (!VoiceDevice.supported || answer.payer == payer) return;
    try {
      final client = Convex(_auth, await _auth.jwt());
      final plan = await client.query('hearing:about', {'payer': payer});
      if (plan case {
        'hears': final bool hears,
        'written': final bool written,
      }) {
        answer.plan(payer: payer, hears: hears, written: written);
      }
    } on Exception {
      // Whatever is wrong with the connection shows elsewhere, and connecting
      // again asks again.
    }
  }

  /// Hands over what the learner said for [text] and returns how to send it.
  /// The words say the same, so an answer goes on without a recording that did
  /// not arrive in time.
  Future<List<String>> record(SpokenAnswer answer, String text) async {
    if (!answer.hears) return const [];
    final handed = await Future.wait([
      for (final sound in answer.of(text)) _record(sound),
    ]);
    return [...handed.nonNulls];
  }

  Future<String?> _record(VoiceSound sound) async {
    try {
      final response = await _hand(
        '/recordings',
        sound.bytes,
        sound.type,
        const Duration(seconds: 15),
      );
      return switch (jsonDecode(response.body)) {
        {'recording': final String name} when response.statusCode == 200 =>
          name,
        _ => null,
      };
    } on Exception catch (error) {
      if (error == AuthFailure.expired) rethrow;
      return null;
    }
  }

  /// Writes down a short piece of speech, for a device that cannot.
  Future<String> writeDown(Uint8List wav, String payer) async {
    final response = await _hand(
      '/hearing?payer=$payer',
      wav,
      'audio/wav',
      const Duration(seconds: 20),
    );
    if (response.statusCode == 200) {
      if (jsonDecode(utf8.decode(response.bodyBytes)) case {
        'text': final String text,
      }) {
        return text;
      }
    }
    throw AuthFailure.unavailable;
  }

  Stream<List<Turn>> watchHome(
    String threadId,
    ValueChanged<Proposal?> onNext,
  ) => _Feed(_auth, threadId, _connect, onNext: onNext).turns;

  /// Use a value from Connections.providers, including 'trial'.
  Future<String> start(String provider) =>
      _mutation('lessons:start', {'provider': provider});

  /// A lost response can mean the message was saved. Check the subscription
  /// before offering another send. HTTP keeps writes out of socket replay.
  /// [materials] are the ids of documents and Library texts that go along.
  Future<void> send(
    String threadId,
    String text, {
    List<String> pictures = const [],
    List<String> materials = const [],
    List<String> recordings = const [],
  }) async {
    await _mutation('lessons:send', {
      'threadId': threadId,
      'text': text,
      if (pictures.isNotEmpty) 'pictures': pictures,
      if (materials.isNotEmpty) 'materials': materials,
      if (recordings.isNotEmpty) 'recordings': recordings,
    });
  }

  /// The newest scene of the lesson, or null when none was saved.
  Future<SceneCheckpoint?> loadScene(String threadId) async {
    final client = Convex(_auth, await _auth.jwt());
    final saved = await client.query('scenes:load', {'threadId': threadId});
    return switch (saved) {
      null => null,
      {'revision': final num revision, 'scene': final String scene}
          when revision >= 1 =>
        (revision: revision.toInt(), scene: scene),
      _ => throw AuthFailure.unavailable,
    };
  }

  /// Saves [scene] if [expectedRevision] is still the newest, 0 before the
  /// first save. After a lost response, repeat the call with exactly the same
  /// arguments. The server saves one [operationId] at most once.
  Future<SceneReceipt> saveScene(
    String threadId, {
    required int expectedRevision,
    required String operationId,
    required String scene,
  }) async {
    final client = Convex(_auth, await _auth.jwt());
    final receipt = await client.mutation('scenes:save', {
      'threadId': threadId,
      'expectedRevision': expectedRevision,
      'operationId': operationId,
      'scene': scene,
    });
    if (receipt case {
      'revision': final num revision,
      'conflict': final bool conflict,
    }) {
      return (revision: revision.toInt(), conflict: conflict);
    }
    throw AuthFailure.unavailable;
  }

  /// What the learner drew in the lesson, on any device.
  Future<SavedDrawings?> loadDrawings(String threadId) async {
    final client = Convex(_auth, await _auth.jwt());
    final saved = await client.query('drawings:load', {'threadId': threadId});
    return switch (saved) {
      null => null,
      {'revision': final num revision, 'book': final String book} => (
        revision: revision.toInt(),
        book: book,
      ),
      _ => throw AuthFailure.unavailable,
    };
  }

  /// Replaces them if [expectedRevision] is still the newest, 0 before the
  /// first save. It can be repeated after a lost response.
  Future<SceneReceipt> saveDrawings(
    String threadId, {
    required int expectedRevision,
    required String book,
  }) async {
    final client = Convex(_auth, await _auth.jwt());
    final receipt = await client.mutation('drawings:save', {
      'threadId': threadId,
      'expectedRevision': expectedRevision,
      'book': book,
    });
    if (receipt case {
      'revision': final num revision,
      'conflict': final bool conflict,
    }) {
      return (revision: revision.toInt(), conflict: conflict);
    }
    throw AuthFailure.unavailable;
  }

  Future<String> _mutation(String path, Map<String, Object> args) async {
    final client = Convex(_auth, await _auth.jwt());
    final id = await client.mutation(path, args);
    if (id is String && id.isNotEmpty) return id;
    throw AuthFailure.unavailable;
  }

  /// The latest page in reading order. Listen again to resume a thread.
  /// Await cancellation before switching accounts to retire the socket and JWT.
  Stream<List<Turn>> watch(String threadId) =>
      _Feed(_auth, threadId, _connect).turns;
}

class _Feed {
  _Feed(this._auth, this._threadId, this._connect, {this.onNext});

  final ValueChanged<Proposal?>? onNext;
  _Query? _next;

  final Auth _auth;
  final String _threadId;
  final ConvexClient Function(String) _connect;
  late final _client = _connect(_auth.deployment.origin);
  Future<String>? _refresh;
  late final _output = StreamController<List<Turn>>(
    onListen: _start,
    onCancel: _dispose,
  );
  Stream<List<Turn>> get turns => _output.stream.distinct(listEquals);

  _Query? _list;
  final _live = <String, _Reply>{};
  final _pending = <(int, int), String>{};
  final _saved = <(int, int), Turn>{};

  /// The words of a stopped reply, until the server has saved them.
  Turn? _read;
  bool _closed = false;
  bool _connected = false;

  Future<String?> _token({required bool forceRefresh}) async {
    // Auth stores only the session. Ask Dartvex to go straight to a JWT. Only
    // the first may be one that other calls use too.
    if (!forceRefresh || _closed) return null;
    final fresh = _connected;
    _connected = true;
    try {
      return await (_refresh ??= _auth.jwt(fresh: fresh));
    } on AuthFailure catch (failure) {
      if (failure == AuthFailure.expired) _fail(failure);
      rethrow;
    } finally {
      _refresh = null;
    }
  }

  Future<void> _start() async {
    try {
      await _client.setAuthWithRefresh(
        fetchToken: _token,
        onAuthChange: (authenticated) {
          if (!authenticated && _list != null) _fail(AuthFailure.unavailable);
        },
      );
      if (_closed || _output.isClosed) return;
      if (onNext case final update?) {
        _next = _listen('home:next', {
          'threadId': _threadId,
        }, (value) => update(_proposal(value)));
      }
      _list = _subscribe({'kind': 'list', 'startOrder': 0}, _snapshot);
    } catch (error) {
      _fail(error);
    }
  }

  _Query _subscribe(Map<String, Object> args, void Function(Map value) update) {
    return _listen(onNext == null ? 'lessons:messages' : 'home:messages', {
      'threadId': _threadId,
      'paginationOpts': {'numItems': 100, 'cursor': null},
      'streamArgs': args,
    }, (value) => update(value as Map));
  }

  _Query _listen(
    String path,
    Map<String, dynamic> args,
    void Function(Object?) update,
  ) {
    final query = _client.subscribe(path, args);
    final listener = query.stream.listen((result) {
      if (_closed || _output.isClosed) return;
      try {
        switch (result) {
          case QuerySuccess(:final value):
            update(value);
          case QueryError(:final data):
            _fail(switch (data) {
              'Sign in first' => AuthFailure.expired,
              'This lesson is not yours' => LessonFailure.inaccessible,
              _ => AuthFailure.unavailable,
            });
          case QueryLoading():
            break;
        }
      } catch (error) {
        _fail(error);
      }
    }, onError: _fail);
    listener.onDone(() {
      if (!_closed) _fail(AuthFailure.unavailable);
    });
    return _Query(query, listener);
  }

  void _snapshot(Map value) {
    _saved.clear();
    _pending.clear();
    final page = value['page'] as List;
    final stopped = (value['stopped'] as num?)?.toInt();
    Map? latest;
    for (final row in page) {
      final speaker = switch (row['role']) {
        'user' => Speaker.learner,
        'assistant' => Speaker.tutor,
        _ => null,
      };
      if (speaker == null) continue;
      if (latest == null || _isAfter(_position(row), _position(latest))) {
        latest = row as Map;
      }
      if (row['status'] == 'failed') continue;
      final activity = row['activity'] is List
          ? (row['activity'] as List).map(_activity).nonNulls.lastOrNull
          : null;
      if (row['status'] == 'pending') {
        if (activity != null && row['order'] != stopped) {
          _pending[_position(row)] = activity;
        }
        continue;
      }
      // Older clients get the question spelled out in parts. Only use that
      // fallback when the structured question cannot be drawn.
      final question =
          speaker == Speaker.tutor &&
              row['status'] == 'success' &&
              row['text'] is String
          ? StudyQuestion.tryParse(row['question'])
          : null;
      final text = question != null
          ? row['text'] as String
          : [
              for (final part in row['parts'] as List)
                if (part case {'type': 'text', 'text': String text}) text,
            ].join('\n');
      final added = Added(
        pictures: _names(row, 'pictures', 'picture'),
        texts: _names(row, 'materials', 'material'),
      );
      if (text.isEmpty && question == null && added.isEmpty) continue;
      final (order, step) = _position(row);
      _saved[(order, step)] = (
        order: order,
        step: step,
        speaker: speaker,
        text: text,
        added: added,
        streaming: false,
        question: question,
        activity: activity,
      );
    }

    final active = <String>{};
    for (final stream in value['streams']['messages'] as List) {
      final position = _position(stream);
      if (stream['saved'] != null || _saved.containsKey(position)) continue;
      final id = stream['streamId'] as String;
      active.add(id);
      if (_live.containsKey(id)) continue;
      final reply = _live[id] = _Reply(position);
      _follow(id, reply);
    }
    for (final id in _live.keys.toSet().difference(active)) {
      final reply = _live.remove(id)!..listener.cancel();
      if (reply.position.$1 == stopped && reply.text.isNotEmpty) {
        _read = reply.turn(streaming: false);
      }
    }
    if (_read case final read?) {
      if (read.order == stopped && !_answered(read.order)) {
        _saved[(read.order, read.step)] = read;
      } else {
        _read = null;
      }
    }
    _emit();
    // A failed attempt can stay in history after a later successful reply. Only
    // the current failure needs attention.
    if (latest == null || active.isNotEmpty) return;
    if (_saved.isNotEmpty && latest['order'] == stopped) {
      if (!_answered(stopped)) {
        _output.addError(ReplyFailure.stopped);
      }
    } else if (latest case {'role': 'assistant', 'status': 'failed'}) {
      _output.addError(ReplyFailure.of(value['refusal']));
    }
  }

  /// A server from before 0.6 knows of only one.
  static List<String> _names(Map row, String many, String one) =>
      switch (row[many]) {
        final List names => names.cast<String>(),
        _ => [?row[one] as String?],
      };

  bool _answered(int? order) => _saved.values.any(
    (turn) => turn.speaker == Speaker.tutor && turn.order == order,
  );

  static bool _isAfter((int, int) a, (int, int) b) =>
      a.$1 == b.$1 ? a.$2 > b.$2 : a.$1 > b.$1;

  static (int, int) _position(Map row) =>
      ((row['order'] as num).toInt(), (row['stepOrder'] as num).toInt());

  void _follow(String id, _Reply reply) {
    reply.listener = _subscribe(
      {
        'kind': 'deltas',
        'cursors': [
          {'streamId': id, 'cursor': reply.cursor},
        ],
      },
      (value) {
        final previous = reply.cursor;
        for (final delta in value['streams']['deltas'] as List) {
          if (delta['streamId'] != id || delta['start'] < reply.cursor) {
            continue;
          }
          if (delta['start'] != reply.cursor) throw AuthFailure.unavailable;
          for (final part in delta['parts'] as List) {
            if (part case {'type': 'text-delta', 'delta': String text}) {
              reply.text.write(text);
              reply.activity = null;
            } else if (part case {
              'type': 'data-activity',
              'data': final value,
            }) {
              reply.activity = _activity(value) ?? reply.activity;
            }
          }
          reply.cursor = (delta['end'] as num).toInt();
        }
        if (reply.cursor == previous) return;
        reply.listener.cancel();
        _follow(id, reply);
        _emit();
      },
    );
  }

  void _emit() {
    final turns = {..._saved};
    for (final reply in _live.values) {
      if (reply.text.isEmpty && reply.activity == null) continue;
      turns[reply.position] = reply.turn(streaming: true);
    }
    for (final entry in _pending.entries) {
      final (order, step) = entry.key;
      turns.putIfAbsent(
        entry.key,
        () => (
          speaker: Speaker.tutor,
          text: '',
          added: const Added(),
          streaming: true,
          order: order,
          step: step,
          question: null,
          activity: entry.value,
        ),
      );
    }
    final sorted = turns.values.toList()
      ..sort(
        (a, b) => a.order == b.order
            ? a.step.compareTo(b.step)
            : a.order.compareTo(b.order),
      );
    _output.add(List.unmodifiable(sorted));
  }

  void _fail(Object error) {
    if (_closed || _output.isClosed) return;
    _output.addError(
      error is AuthFailure || error is LessonFailure
          ? error
          : AuthFailure.unavailable,
    );
    _output.close();
  }

  Future<void> _dispose() async {
    _closed = true;
    await _list?.cancel();
    await _next?.cancel();
    for (final reply in _live.values) {
      await reply.listener.cancel();
    }
    await _client.close();
    // An outstanding 401 can still clear secure storage. Finish that before
    // the next account writes its session.
    try {
      await _refresh;
    } on Exception {
      // The token fetch already reports failures to Dartvex.
    }
  }
}

// Never turn arbitrary stream data or private tool arguments into UI text.
String? _activity(Object? value) => switch (value) {
  'noting' => 'Saving a note…',
  'forgetting' => 'Removing a note…',
  'recalling' => 'Looking back at your notes…',
  'grading' => 'Checking your answer…',
  'updating_profile' => 'Updating your study plan…',
  'proposing' => 'Planning your next lesson…',
  'asking' => 'Preparing a question…',
  'searching' => 'Looking up sources…',
  'drawing' => 'Drawing on the desk…',
  'reading' => 'Reading your documents…',
  'indexing' => 'Going through the whole document…',
  _ => null,
};

class _Reply {
  String? activity;
  _Reply(this.position);
  final (int, int) position;
  late _Query listener;
  int cursor = 0;
  final text = StringBuffer();

  Turn turn({required bool streaming}) => (
    speaker: Speaker.tutor,
    text: text.toString(),
    added: const Added(),
    streaming: streaming,
    question: null,
    activity: streaming ? activity : null,
    order: position.$1,
    step: position.$2,
  );
}

class _Query {
  _Query(this.query, this.listener);
  final ConvexSubscription query;
  final StreamSubscription<QueryResult> listener;

  Future<void> cancel() {
    final done = listener.cancel();
    query.cancel();
    return done;
  }
}

Proposal? _proposal(Object? value) {
  if (value == null) return null;
  Option option(Map row) =>
      (title: row['title'] as String, why: row['why'] as String);
  if (value case {'pick': Map pick, 'alternatives': List others}) {
    final id = value['proposalId'] as String?;
    return (
      id: id == '' ? null : id,
      pick: option(pick),
      scope: pick['scope'] as String?,
      minutes: pick['minutes'] as num?,
      alternatives: others.cast<Map>().map(option).toList(),
    );
  }
  throw AuthFailure.unavailable;
}
