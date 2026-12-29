import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learner/network_lesson.dart';
import 'package:learner_ui/composition/engine.dart';
import 'package:learner_ui/composition/network/book.dart';
import 'package:learner_ui/composition/network/surface.dart';
import 'package:learner_ui/study.dart';
import 'package:material_ui/material_ui.dart';

class _SlowStorage extends Fake implements FlutterSecureStorage {
  final first = Completer<void>();
  final writes = <String>[];

  @override
  dynamic noSuchMethod(Invocation call) {
    if (call.memberName != #write) return super.noSuchMethod(call);
    writes.add(call.namedArguments[#value] as String);
    return writes.length == 1 ? first.future : Future<void>.value();
  }
}

void main() {
  test('a tutor sketch reopens with its labels and one attributed undo', () {
    final book = NetworkBook.sketch();
    book.current.illustrate(
      strokes: const [
        [Offset.zero, Offset(60, 45)],
      ],
      notes: {Offset.zero: 'Pole'},
    );
    book.duplicate();
    book.current.remove(book.current.notes.single.id);
    final saved = NetworkBook.restore(book.save());
    expect(saved.finding, isEmpty);
    expect(saved.current.notes, isEmpty);
    saved.current.undo();
    expect(saved.current.notes.single.label, isTrue);
    final original = saved.takes.first;
    expect(original.session.history.single.author, Author.tutor);
    original.undo();
    expect(original.notes, isEmpty);
    expect(original.ink, isEmpty);
    expect(saved.current.ink, hasLength(1));
  });

  test(
    'a tutor fault keeps the current sketch and needs room for both versions',
    () {
      final book = NetworkBook.sketch();
      for (var i = 0; i < 30; i++) {
        book.newSketch();
      }
      final before = book.save();
      expect(
        () => book.prepare(NetworkSetup.outage, turn: 8),
        throwsA(isA<Problem>()),
      );
      expect(book.save(), before);
      book.prepare(NetworkSetup.relay, turn: 8);
      expect(book.takes, hasLength(32));
      book.index = 0;
      book.prepare(NetworkSetup.relay, turn: 8);
      expect(book.current.hops, 4);
      expect(book.takes, hasLength(32));
    },
  );

  testWidgets('a slow save cannot overtake the next drawing', (t) async {
    final storage = _SlowStorage();
    final store = NetworkDraft(storage, 'delayed');
    final book = NetworkBook();
    final first = expectLater(
      store.write(book),
      throwsA(isA<TimeoutException>()),
    );
    await t.pump();
    await t.pump(const Duration(seconds: 6));
    await first;
    book.duplicate();
    final expired = expectLater(
      store.write(book),
      throwsA(isA<TimeoutException>()),
    );
    await t.pump(const Duration(seconds: 6));
    await expired;
    book.duplicate();
    final last = store.write(book);
    await t.pump();
    expect(storage.writes, hasLength(1));
    storage.first.complete();
    await t.pump();
    await last;
    expect(storage.writes, hasLength(2));
    expect(NetworkBook.restore(storage.writes.last).takes, hasLength(3));
  });

  test('a checkpoint can start after a trimmed edit and retain newer undo', () {
    final book = NetworkBook();
    final t = book.current;
    for (var i = 0; i < 500; i++) {
      t.note(Offset.zero, 'Temporary');
      t.undo();
    }
    t.power('Server');
    final saved = book.save();
    expect(saved.length, lessThan(600000));
    final restored = NetworkBook.restore(saved).current;
    expect(restored.devices['Server']!.online, isFalse);
    restored.undo();
    expect(restored.devices['Server']!.online, isTrue);
    expect(restored.canUndo, isFalse);
  });
  test('recovery backs up the earlier bytes before enabling saves', () async {
    FlutterSecureStorage.setMockInitialValues({'bad': 'broken'});
    const store = NetworkDraft(FlutterSecureStorage(), 'bad');
    final book = NetworkBook()..prepare(NetworkSetup.outage);
    await store.recover(book);
    expect((await store.read()).takes, hasLength(2));
    expect((await store.storage.readAll()).values, contains('broken'));
  });
  test(
    'a tutor changes the selected branch once, including after a restart',
    () {
      final book = NetworkBook()..prepare(NetworkSetup.relay, turn: 1);
      book.current.note(Offset.zero, 'First');
      book.duplicate();
      book.current.note(const Offset(10, 20), 'Keep this too');
      book.prepare(NetworkSetup.outage, turn: 2);
      expect(book.takes.map((t) => t.notes.length), [1, 2, 2]);
      expect(book.takes.map((t) => t.hops), [4, 4, 0]);
      final saved = NetworkBook.restore(book.save());
      saved.current.undo();
      saved.prepare(NetworkSetup.outage, turn: 2);
      expect(saved.takes.map((t) => t.hops), [4, 4, 4]);
      saved.prepare(NetworkSetup.backup, turn: 3);
      expect(saved.current.resilient, isTrue);
      expect(saved.takes[2].resilient, isFalse);
      saved.prepare(NetworkSetup.outage, turn: 4);
      expect(saved.current.canChallenge, isTrue);
      expect(saved.current.resilient, isFalse);
      expect(saved.current.session.history.single.author, Author.tutor);
      expect(saved.finding, isNot(contains('Keep this too')));
    },
  );

  test(
    'a failed setup cannot erase the original or create a partial drawing',
    () {
      final book = NetworkBook();
      book.current.power('Laptop');
      final before = book.save();
      expect(
        () => book.prepare(NetworkSetup.outage, turn: 1),
        throwsA(isA<Problem>()),
      );
      expect(book.save(), before);
      book.current.power('Laptop');
      book.prepare(NetworkSetup.outage, turn: 1);
      expect(book.takes.map((t) => t.hops), [0, 4, 0]);
    },
  );

  testWidgets(
    'a damaged local save is never replaced with the temporary drawing',
    (t) async {
      FlutterSecureStorage.setMockInitialValues({'bad': '{"version":45}'});
      const store = NetworkDraft(FlutterSecureStorage(), 'bad');
      var left = false;
      await t.pumpWidget(
        MaterialApp(
          theme: const Study(true).theme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: NetworkLesson(store: store, leave: () => left = true),
        ),
      );
      await t.pumpAndSettle();
      expect(find.textContaining('temporary drawing'), findsOneWidget);
      await t.tap(find.text('Show me'));
      await t.pumpAndSettle();
      expect(t.widget<DeskSurface>(find.byType(DeskSurface)).take.hops, 4);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(left, isFalse);
      expect(find.textContaining('will be lost'), findsOneWidget);
      await t.pageBack();
      // This fake records exit without removing the progress indicator.
      await t.pump();
      expect(left, isTrue);
      expect(await store.storage.read(key: 'bad'), '{"version":45}');
    },
  );
}
