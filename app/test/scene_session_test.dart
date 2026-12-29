import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:learner/auth.dart';
import 'package:learner/lessons.dart';
import 'package:learner/scene_draft.dart';
import 'package:learner/scene_session.dart';
import 'package:learner_ui/composition/bench/circuit.dart';
import 'package:learner_ui/composition/engine.dart';

import 'voice_fake.dart';

typedef _Call = ({int expected, String operation, String scene});

/// The rules of backend/convex/scenes.ts, with answers that can wait or get
/// lost after the save landed.
class _Store extends Fake with SilentLessons implements Lessons {
  final rows = <_Call>[];
  final calls = <_Call>[];
  Completer<void>? gate;
  Completer<void>? loadGate;
  int loads = 0;
  Exception? failure;
  bool loseAnswer = false;

  void saveElsewhere(String scene) => rows.add((
    expected: rows.length,
    operation: 'elsewhere${rows.length}',
    scene: scene,
  ));

  @override
  Future<SceneCheckpoint?> loadScene(String threadId) async {
    loads++;
    if (failure case final error?) throw error;
    final found = rows.isEmpty
        ? null
        : (revision: rows.length, scene: rows.last.scene);
    await loadGate?.future;
    return found;
  }

  @override
  Future<SceneReceipt> saveScene(
    String threadId, {
    required int expectedRevision,
    required String operationId,
    required String scene,
  }) async {
    final call = (
      expected: expectedRevision,
      operation: operationId,
      scene: scene,
    );
    calls.add(call);
    await gate?.future;
    if (failure case final error?) throw error;
    final at = rows.indexWhere((row) => row.operation == operationId);
    if (at >= 0) {
      if (rows[at] != call) throw StateError('A retry changed its arguments');
      return (revision: at + 1, conflict: false);
    }
    if (rows.length != expectedRevision) {
      return (revision: rows.length, conflict: true);
    }
    rows.add(call);
    if (loseAnswer) throw TimeoutException('lost');
    return (revision: rows.length, conflict: false);
  }
}

class _BrokenStorage extends Fake implements FlutterSecureStorage {
  @override
  dynamic noSuchMethod(Invocation _) =>
      Future<Never>.error(Exception('locked'));
}

SceneDrafts _draftsOf(
  String account, {
  String site = 'https://example.test',
  String deployment = 'https://api.example.test',
  FlutterSecureStorage storage = const FlutterSecureStorage(),
}) => SceneDrafts(
  Auth(
    MockClient((_) async => fail('Unexpected request')),
    site: Uri.parse(site),
    deployment: Uri.parse(deployment),
    storage: storage,
  ),
  account,
);

void main() {
  late _Store store;
  late List<Exception> refusals;
  setUp(() {
    store = _Store();
    refusals = [];
  });

  Future<SceneSync> opened(
    WidgetTester t, {
    bool readOnly = false,
    SceneDrafts? drafts,
  }) async {
    final sync = SceneSync(
      lessons: store,
      threadId: 'thread',
      readOnly: readOnly,
      onRefused: refusals.add,
      drafts: drafts,
      usable: (scene) => !scene.startsWith('newer'),
    );
    addTearDown(sync.dispose);
    await sync.load();
    return sync;
  }

  List<String> saved() => [for (final row in store.rows) row.scene];

  testWidgets('saves one at a time and keeps only the newest waiting edit', (
    t,
  ) async {
    final sync = await opened(t);
    expect(sync.scene, isNull);
    final gate = store.gate = Completer();
    sync.save('a');
    await t.pump();
    sync
      ..save('b')
      ..save('c');
    await t.pump();
    expect(store.calls, hasLength(1));
    expect(sync.saving, SceneSaving.saving);
    gate.complete();
    await t.pump();
    expect(saved(), ['a', 'c']);
    expect(store.calls.map((c) => c.expected), [0, 1]);
    expect(sync.saving, SceneSaving.saved);
    expect(sync.unsaved, isFalse);
  });

  testWidgets('a lost answer is retried unchanged before newer work', (
    t,
  ) async {
    store.saveElsewhere('start');
    final sync = await opened(t);
    expect(sync.scene, 'start');
    store.loseAnswer = true;
    sync.save('a');
    await t.pump();
    expect(sync.saving, SceneSaving.retrying);
    sync.save('b');
    await t.pump();
    expect(store.calls, hasLength(1));
    store.loseAnswer = false;
    await t.pump(const Duration(seconds: 3));
    expect(store.calls, hasLength(3));
    expect(store.calls[1], store.calls[0]);
    expect(saved(), ['start', 'a', 'b']);
    expect(sync.saving, SceneSaving.saved);
  });

  testWidgets('an edit made as a save finishes is saved too', (t) async {
    final sync = await opened(t);
    var edited = false;
    sync.addListener(() {
      if (sync.saving != SceneSaving.saved || sync.unsaved || edited) return;
      edited = true;
      scheduleMicrotask(() => sync.save('b'));
    });
    sync.save('a');
    await t.pump();
    await t.pump();
    expect(saved(), ['a', 'b']);
    expect(sync.unsaved, isFalse);
  });

  testWidgets('an early retry leaves no second one behind', (t) async {
    final sync = await opened(t);
    store.failure = AuthFailure.unavailable;
    sync.save('a');
    await t.pump();
    sync.resume();
    await t.pump();
    store.failure = null;
    expect(await sync.flush(), isTrue);
    await t.pump(const Duration(minutes: 5));
    expect(store.calls, hasLength(3));
    expect(store.calls.toSet(), hasLength(1));
  });

  testWidgets('returning to the app retries at once', (t) async {
    final sync = await opened(t);
    store.failure = AuthFailure.unavailable;
    sync.save('a');
    await t.pump();
    store.failure = null;
    sync.resume();
    await t.pump();
    expect(saved(), ['a']);
  });

  group('a conflict', () {
    Future<SceneSync> conflicted(WidgetTester t, String theirs) async {
      final sync = await opened(t);
      store.saveElsewhere(theirs);
      sync.save('mine');
      await t.pump();
      return sync;
    }

    testWidgets('writes nothing and keeps the draft until a choice', (t) async {
      final sync = await conflicted(t, 'theirs');
      expect(sync.saving, SceneSaving.conflict);
      expect(sync.scene, 'mine');
      expect(sync.theirs, (revision: 1, scene: 'theirs'));
      sync.save('mine, later');
      expect(await sync.flush(), isFalse);
      await t.pump(const Duration(minutes: 5));
      expect(store.calls, hasLength(1));
      sync.keepMine();
      await t.pump();
      expect(saved(), ['theirs', 'mine, later']);
      expect(sync.saving, SceneSaving.saved);
      expect(sync.opening, 1);
    });

    testWidgets('can open the saved work instead', (t) async {
      final sync = await conflicted(t, 'theirs');
      sync.useTheirs();
      expect(sync.scene, 'theirs');
      expect(sync.opening, 2);
      expect(sync.unsaved, isFalse);
      sync.save('next');
      await t.pump();
      expect(saved(), ['theirs', 'next']);
    });

    testWidgets('needs no choice when both sides are the same', (t) async {
      final sync = await conflicted(t, 'mine');
      expect(sync.saving, SceneSaving.saved);
      expect(sync.unsaved, isFalse);
      expect(sync.opening, 1);
    });

    testWidgets('checks once at a time and saves right after a choice', (
      t,
    ) async {
      final sync = await opened(t);
      store.saveElsewhere('theirs');
      final slow = store.loadGate = Completer();
      sync.save('mine');
      await t.pump();
      unawaited(sync.fetchTheirs());
      unawaited(sync.fetchTheirs());
      expect(store.loads, 2);
      slow.complete();
      sync.addListener(() {
        // The earliest moment anyone could choose.
        if (sync.theirs != null) sync.keepMine();
      });
      await t.pump();
      expect(saved(), ['theirs', 'mine']);
      expect(sync.unsaved, isFalse);
      expect(sync.saving, SceneSaving.saved);
    });

    testWidgets('a later conflict offers the later work', (t) async {
      final sync = await conflicted(t, 'theirs');
      store.saveElsewhere('theirs, later');
      sync.keepMine();
      await t.pump();
      expect(sync.saving, SceneSaving.conflict);
      expect(sync.theirs, (revision: 2, scene: 'theirs, later'));
      sync.keepMine();
      await t.pump();
      expect(saved(), ['theirs', 'theirs, later', 'mine']);
    });

    testWidgets('can check again after the saved work failed to load', (
      t,
    ) async {
      final sync = await opened(t);
      store.saveElsewhere('theirs');
      final slow = store.loadGate = Completer();
      sync.save('mine');
      await t.pump();
      slow.completeError(AuthFailure.unavailable);
      await t.pump();
      expect(sync.theirs, isNull);
      sync.keepMine();
      store.loadGate = null;
      await sync.fetchTheirs();
      expect(sync.theirs, (revision: 1, scene: 'theirs'));
      expect(saved(), ['theirs']);
    });

    testWidgets('never covers work from a newer version', (t) async {
      final sync = await conflicted(t, 'newer work');
      sync
        ..keepMine()
        ..useTheirs();
      await t.pump();
      expect(saved(), ['newer work']);
      expect(sync.scene, 'mine');
      expect(sync.unsaved, isTrue);
    });
  });

  testWidgets('an unavailable scene is left alone', (t) async {
    store.saveElsewhere('newer work');
    final sync = await opened(t);
    expect(sync.access, SceneAccess.unavailable);
    sync.save('replacement');
    await t.pump();
    expect(store.calls, isEmpty);
  });

  testWidgets('a failed load can be repeated and never opens an empty scene', (
    t,
  ) async {
    store
      ..saveElsewhere('start')
      ..failure = AuthFailure.unavailable;
    final sync = await opened(t);
    expect(sync.access, SceneAccess.offline);
    sync.save('replacement');
    await t.pump();
    expect(store.calls, isEmpty);
    store.failure = null;
    await sync.load();
    expect(sync.scene, 'start');
  });

  testWidgets('a read-only scene is never written', (t) async {
    store.saveElsewhere('start');
    final sync = await opened(t, readOnly: true);
    sync.save('a');
    await t.pump();
    expect(sync.scene, 'start');
    expect(store.calls, isEmpty);
  });

  testWidgets('a scene over the limit stays local until it fits', (t) async {
    final sync = await opened(t);
    sync.save('é' * (maxSceneBytes ~/ 2 + 1));
    await t.pump();
    expect(sync.saving, SceneSaving.tooLarge);
    expect(sync.unsaved, isTrue);
    expect(store.calls, isEmpty);
    sync.save('small');
    await t.pump();
    expect(saved(), ['small']);
    expect(sync.saving, SceneSaving.saved);
  });

  for (final reason in const <Exception>[
    AuthFailure.expired,
    LessonFailure.inaccessible,
  ]) {
    testWidgets('$reason stops syncing and reports once', (t) async {
      final sync = await opened(t);
      store.failure = reason;
      sync.save('a');
      await t.pump();
      sync.save('b');
      await t.pump(const Duration(minutes: 5));
      expect(refusals, [reason]);
      expect(store.calls, hasLength(1));
    });
  }

  testWidgets('closing waits for the call that holds the token', (t) async {
    final sync = await opened(t);
    final gate = store.gate = Completer();
    sync.save('a');
    await t.pump();
    sync.save('b');
    var closed = false;
    unawaited(sync.close().then((_) => closed = true));
    await t.pump();
    expect(closed, isFalse);
    gate.complete();
    await t.pump();
    expect(closed, isTrue);
    expect(store.calls, hasLength(1));
  });

  testWidgets('a refused scene is not repeated, but the next edit is tried', (
    t,
  ) async {
    final sync = await opened(t);
    store.failure = SceneFailure.refused;
    sync.save('a');
    await t.pump(const Duration(minutes: 5));
    await t.pump(const Duration(minutes: 5));
    expect(store.calls, hasLength(1));
    expect(sync.saving, SceneSaving.refused);
    expect(sync.unsaved, isTrue);
    store.failure = null;
    sync.save('b');
    await t.pump();
    expect(saved(), ['b']);
  });

  group('work kept on this device', () {
    late SceneDrafts drafts;
    setUp(() {
      FlutterSecureStorage.setMockInitialValues({'session': 'mine'});
      drafts = _draftsOf('me');
    });

    /// Edits while the server refuses with [reason], and never comes back.
    Future<void> interrupted(
      WidgetTester t, [
      Exception reason = AuthFailure.unavailable,
    ]) async {
      final sync = await opened(t, drafts: drafts);
      store.failure = reason;
      sync.save('mine');
      await t.pump();
      await sync.close();
      store
        ..failure = null
        ..calls.clear();
    }

    for (final reason in [AuthFailure.unavailable, AuthFailure.expired]) {
      testWidgets('returns and is saved after $reason', (t) async {
        store.saveElsewhere('start');
        await interrupted(t, reason);
        final sync = await opened(t, drafts: drafts);
        expect(sync.scene, 'mine');
        await t.pump();
        expect(saved(), ['start', 'mine']);
        await sync.close();
        expect(await const FlutterSecureStorage().readAll(), {
          'session': 'mine',
        });
      });
    }

    for (final keep in [true, false]) {
      testWidgets('asks first when the saved work changed (keep=$keep)', (
        t,
      ) async {
        await interrupted(t);
        store.saveElsewhere('theirs');
        final sync = await opened(t, drafts: drafts);
        await t.pump();
        expect(sync.saving, SceneSaving.conflict);
        expect(sync.scene, 'mine');
        expect(sync.theirs, (revision: 1, scene: 'theirs'));
        expect(store.calls, isEmpty);
        keep ? sync.keepMine() : sync.useTheirs();
        await t.pump();
        expect(saved(), ['theirs', if (keep) 'mine']);
        await sync.close();
        expect(await drafts.read('thread'), isNull);
      });
    }

    testWidgets('needs nothing when its save had landed', (t) async {
      await interrupted(t);
      store.saveElsewhere('mine');
      final sync = await opened(t, drafts: drafts);
      await sync.close();
      expect(sync.unsaved, isFalse);
      expect(store.calls, isEmpty);
      expect(await drafts.read('thread'), isNull);
    });

    testWidgets('stays put until the owner has been checked', (t) async {
      await interrupted(t);
      store.failure = LessonFailure.inaccessible;
      final sync = await opened(t, drafts: drafts);
      expect(sync.scene, isNull);
      expect(refusals, [LessonFailure.inaccessible]);
      expect(await drafts.read('thread'), isNotNull);
    });

    testWidgets('is neither shown nor removed while read-only', (t) async {
      await interrupted(t);
      final sync = await opened(t, drafts: drafts, readOnly: true);
      await sync.close();
      expect(sync.scene, isNull);
      expect(await drafts.read('thread'), isNotNull);
    });

    testWidgets('a save that finishes while closing clears it', (t) async {
      final sync = await opened(t, drafts: drafts);
      final gate = store.gate = Completer();
      sync.save('mine');
      await t.pump();
      expect(await drafts.read('thread'), (revision: 0, scene: 'mine'));
      final closed = sync.close();
      gate.complete();
      await closed;
      expect(await drafts.read('thread'), isNull);
    });

    testWidgets('an explicit discard clears it', (t) async {
      final sync = await opened(t, drafts: drafts);
      store.failure = AuthFailure.unavailable;
      sync.save('mine');
      await t.pump();
      expect(await sync.isKept(), isTrue);
      sync.discard();
      await sync.close();
      expect(await drafts.read('thread'), isNull);
    });

    testWidgets('broken storage never stops an online save', (t) async {
      final sync = await opened(
        t,
        drafts: _draftsOf('me', storage: _BrokenStorage()),
      );
      sync.save('mine');
      await t.pump();
      expect(saved(), ['mine']);
      store.failure = AuthFailure.unavailable;
      sync.save('later');
      await t.pump();
      expect(await sync.isKept(), isFalse);
      expect(sync.saving, SceneSaving.retrying);
    });

    test('belongs to one site, deployment, account and lesson', () async {
      await drafts.write('thread', (revision: 2, scene: 'mine'));
      expect(await drafts.read('thread'), (revision: 2, scene: 'mine'));
      expect(await drafts.read('another'), isNull);
      for (final other in [
        _draftsOf('you'),
        _draftsOf('me', site: 'https://other.test'),
        _draftsOf('me', deployment: 'https://other.test'),
      ]) {
        expect(await other.read('thread'), isNull);
        await other.clear('thread');
      }
      expect(await drafts.read('thread'), isNotNull);
    });
  });

  group('while the learner decides about unsaved work', () {
    late SceneDrafts drafts;
    late SceneSync sync;
    Future<void> decide(WidgetTester t) async {
      FlutterSecureStorage.setMockInitialValues({});
      drafts = _draftsOf('me');
      sync = await opened(t, drafts: drafts);
      store.failure = AuthFailure.unavailable;
      sync.save('mine');
      await t.pump();
      expect(await sync.saveOrPause(), isFalse);
      store
        ..failure = null
        ..calls.clear();
    }

    testWidgets('nothing is sent, and staying saves the newest work', (
      t,
    ) async {
      await decide(t);
      sync.resume();
      sync.save('mine, later');
      await t.pump(const Duration(minutes: 5));
      expect(store.calls, isEmpty);
      sync.resumeSaving();
      await t.pump();
      expect(saved(), ['mine', 'mine, later']);
      expect(sync.saving, SceneSaving.saved);
    });

    testWidgets('a discard is final', (t) async {
      await decide(t);
      sync.discard();
      sync.save('mine, later');
      await t.pump(const Duration(minutes: 5));
      await sync.close();
      expect(store.calls, isEmpty);
      expect(await drafts.read('thread'), isNull);
    });
  });

  testWidgets('a conflict that arrives after a discard brings nothing back', (
    t,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    final drafts = _draftsOf('me');
    final sync = await opened(t, drafts: drafts);
    store.saveElsewhere('theirs');
    final gate = store.gate = Completer();
    sync.save('mine');
    await t.pump();
    sync.discard();
    gate.complete();
    await sync.close();
    expect(sync.unsaved, isFalse);
    expect(await drafts.read('thread'), isNull);
  });

  test('a reading is only offered when the model has one', () {
    expect(
      benchReading(null),
      'On my bench the meter reads 2.00 A with the dial at 2.0 Ω.',
    );
    final bench = newBench();
    // Joins the battery's two ends.
    bench.edit({
      'wire1': Part('wire@1', {
        ...bench.parts['wire1']!.inputs,
        'to': const Ref('battery', 'left'),
      }),
    });
    expect(bench.amps, isA<Problem>());
    expect(benchReading(bench.save()), isNull);
    expect(benchReading('damaged'), isNull);
  });
}
