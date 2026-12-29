import 'dart:async';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:learner/auth.dart';
import 'package:learner/drawing_sync.dart';
import 'package:learner/lessons.dart';
import 'package:learner/network_lesson.dart';
import 'package:learner/scene_draft.dart';
import 'package:learner_ui/composition/network/book.dart';
import 'package:learner_ui/composition/network/diagram.dart';
import 'package:learner_ui/composition/network/surface.dart';
import 'package:material_ui/material_ui.dart';

import 'voice_fake.dart';

/// Behaves as backend/convex/drawings.ts, for the devices that share it.
class _Server extends Fake with SilentLessons implements Lessons {
  SavedDrawings? saved;
  bool offline = false;
  AuthFailure failure = AuthFailure.unavailable;
  int saves = 0, tries = 0;
  Completer<void>? slow;

  @override
  Future<SavedDrawings?> loadDrawings(String threadId) async {
    await slow?.future;
    if (offline) throw AuthFailure.unavailable;
    return saved;
  }

  @override
  Future<SceneReceipt> saveDrawings(
    String threadId, {
    required int expectedRevision,
    required String book,
  }) async {
    tries++;
    if (offline || failure != AuthFailure.unavailable) throw failure;
    saves++;
    final current = saved?.revision ?? 0;
    if (saved?.book == book) return (revision: current, conflict: false);
    if (current != expectedRevision) return (revision: current, conflict: true);
    saved = (revision: current + 1, book: book);
    return (revision: current + 1, conflict: false);
  }
}

List<Offset> line(double y) => [Offset(0, y), Offset(40, y), Offset(90, y)];

/// The heights of the lines in each drawing of [book].
List<List<double>> drawn(NetworkBook book) => [
  for (final take in book.takes)
    [for (final stroke in take.ink.values) stroke.first.dy.roundToDouble()],
];

void main() {
  late _Server server;
  setUp(() {
    server = _Server();
    FlutterSecureStorage.setMockInitialValues({});
  });

  DrawingSync device() => DrawingSync(server, 'thread', (_) async {});

  /// What opening the lesson does.
  Future<void> open(DrawingSync sync, NetworkBook book) async {
    if (await sync.pull(book) case final theirs?) {
      expect(sync.merge(book, theirs), isTrue);
    }
    sync.changed(book);
    await sync.flush();
  }

  Future<void> draw(DrawingSync sync, NetworkBook book, double y) async {
    book.current.draw(line(y));
    sync.changed(book);
    await sync.flush();
  }

  test('a drawing reads the same after a trip', () {
    final book = NetworkBook.sketch()..current.draw(line(1));
    book
      ..newNetwork()
      ..newSketch()
      ..current.draw(line(2));
    expect(NetworkBook.restore(book.save()).contents, book.contents);
    expect(
      NetworkBook.restore(book.save(limit: DrawingSync.limit)).contents,
      book.contents,
    );
  });

  test('a drawing goes from one device to the other and back', () async {
    final mac = device(), phone = device();
    final onMac = NetworkBook.sketch(), onPhone = NetworkBook.sketch();
    await open(mac, onMac);
    expect(server.saves, 0, reason: 'an empty page is no work');
    await draw(mac, onMac, 1);
    await open(phone, onPhone);
    expect(drawn(onPhone), [
      [1],
    ]);
    await draw(phone, onPhone, 2);
    await open(mac, onMac);
    expect(drawn(onMac), [
      [1, 2],
    ]);
    // Nothing is left to say.
    final saves = server.saves;
    await open(mac, onMac);
    await open(phone, onPhone);
    expect(server.saves, saves);
  });

  test('work on both devices is kept, once', () async {
    final mac = device(), phone = device();
    final onMac = NetworkBook.sketch(), onPhone = NetworkBook.sketch();
    await draw(mac, onMac, 1);
    onMac.newSketch();
    await draw(mac, onMac, 5);
    await open(phone, onPhone);

    server.offline = true;
    onPhone.index = 0;
    await draw(phone, onPhone, 2);
    server.offline = false;
    onMac.index = 0;
    await draw(mac, onMac, 3);

    // The phone is behind, hears so, and brings both together.
    final behind = Completer<void>();
    phone.onBehind = behind.complete;
    phone.changed(onPhone);
    await phone.flush();
    await behind.future;
    await open(phone, onPhone);
    expect(drawn(onPhone), [
      [1, 2],
      [5],
      [1, 3],
    ]);
    expect(onPhone.index, 0, reason: 'the open drawing stays open');
    for (var i = 0; i < 2; i++) {
      await open(mac, onMac);
      await open(phone, onPhone);
    }
    expect(drawn(onMac), [
      [1, 2],
      [5],
      [1, 3],
    ]);
    expect(drawn(onPhone), drawn(onMac));
  });

  test(
    'the device that hears of a merge last keeps its own work too',
    () async {
      final mac = device(), phone = device();
      final onMac = NetworkBook.sketch(), onPhone = NetworkBook.sketch();
      await draw(mac, onMac, 1);
      onPhone.current.draw(line(2));
      await open(phone, onPhone);
      expect(drawn(onPhone), [
        [2],
        [1],
      ]);
      await open(mac, onMac);
      expect(drawn(onMac), drawn(onPhone));
      expect(drawn(NetworkBook.restore(server.saved!.book)), drawn(onPhone));
    },
  );

  test('an old copy on the device never passes for a new change', () async {
    final mac = device(), phone = device();
    final onMac = NetworkBook.sketch(), onPhone = NetworkBook.sketch();
    await draw(mac, onMac, 1);
    final kept = onMac.save();
    await open(phone, onPhone);
    await draw(phone, onPhone, 2);
    // The Mac hears of it, but closes before it could keep that.
    expect(mac.merge(onMac, (await mac.pull(onMac))!), isTrue);
    final again = NetworkBook.restore(kept);
    await open(device(), again);
    expect(drawn(again), [
      [1, 2],
    ]);
    expect(drawn(NetworkBook.restore(server.saved!.book)), [
      [1, 2],
    ]);
  });

  test('an answer older than the last save changes nothing', () async {
    final mac = device();
    final book = NetworkBook.sketch();
    await draw(mac, book, 1);
    final old = (revision: 1, book: NetworkBook.restore(book.save()));
    await draw(mac, book, 2);
    expect(mac.merge(book, old), isTrue);
    expect(drawn(book), [
      [1, 2],
    ]);
  });

  test('a drawing and its duplicate stay two, without end', () async {
    final mac = device(), phone = device();
    final onMac = NetworkBook.sketch(), onPhone = NetworkBook.sketch();
    onMac
      ..current.draw(line(1))
      ..duplicate();
    await open(mac, onMac);
    await open(phone, onPhone);
    expect(drawn(onPhone), [
      [1],
      [1],
    ]);
    final saves = server.saves;
    await open(mac, onMac);
    await open(phone, onPhone);
    expect(server.saves, saves);
  });

  for (final (removed, left) in [
    (2, [1, 2]),
    (1, [1, 3]),
  ]) {
    test('drawing ${removed + 1} that was removed stays away', () async {
      final mac = device(), phone = device();
      final onMac = NetworkBook.sketch(), onPhone = NetworkBook.sketch();
      onMac.current.draw(line(1));
      onMac
        ..newSketch()
        ..current.draw(line(2))
        ..newSketch()
        ..current.draw(line(3));
      await open(mac, onMac);
      await open(phone, onPhone);
      expect(drawn(onPhone), hasLength(3));
      onMac
        ..takes.removeAt(removed)
        ..labels.removeAt(removed)
        ..index = 0;
      await open(mac, onMac);
      // What this device changed meanwhile is kept.
      onPhone.index = 0;
      onPhone.current.draw(line(9));
      await open(phone, onPhone);
      await open(mac, onMac);
      final expected = [
        [1.0, 9.0],
        [left.last.toDouble()],
      ];
      expect(drawn(onPhone), expected);
      expect(drawn(onMac), expected);
    });
  }

  test('erasing everything goes along too', () async {
    final mac = device(), phone = device();
    final onMac = NetworkBook.sketch(), onPhone = NetworkBook.sketch();
    await draw(mac, onMac, 1);
    await open(phone, onPhone);
    onMac.current.undo();
    mac.changed(onMac);
    await mac.flush();
    await open(phone, onPhone);
    expect(drawn(onPhone), [<double>[]]);
  });

  testWidgets('without a session it does not keep trying', (t) async {
    final sync = device();
    final book = NetworkBook.sketch()..current.draw(line(1));
    server.failure = AuthFailure.expired;
    sync.changed(book);
    await t.pump(const Duration(minutes: 30));
    expect(server.tries, 1);
  });

  test('what is only for this device is not sent', () async {
    final book = NetworkBook.sketch();
    await draw(device(), book, 1);
    expect(server.saved!.book, isNot(contains('agreed')));
    expect(NetworkBook.restore(book.save()).agreed!.revision, 1);
  });

  testWidgets('a failed send is tried again without another stroke', (t) async {
    final sync = device();
    final book = NetworkBook.sketch()..current.draw(line(1));
    server.offline = true;
    sync.changed(book);
    await t.pump(const Duration(minutes: 1));
    expect(server.saved, isNull);
    server.offline = false;
    for (var i = 0; i < 3; i++) {
      await t.pump(const Duration(minutes: 1));
    }
    expect(server.saves, 1);
    // A closed lesson leaves no timer behind, which the test would notice.
    server.offline = true;
    book.current.draw(line(2));
    sync.changed(book);
    await sync.close();
    expect(server.saves, 1);
  });

  test('a drawing too large for the account says so until it fits', () async {
    final sync = device();
    final book = NetworkBook.sketch();
    final random = Random(1);
    while (book.save().length < DrawingSync.limit * 1.3) {
      for (var page = 0; page < 6; page++) {
        if (book.takes.length <= page) book.newSketch();
        book.takes[page].draw([
          for (var i = 0; i < 400; i++)
            Offset(random.nextDouble() * 900, random.nextDouble() * 900),
        ]);
      }
    }
    var told = 0;
    sync
      ..onTooLarge = (() => told++)
      ..changed(book);
    await sync.flush();
    expect((sync.tooLarge, told, server.saves), (true, 1, 0));
    final less = NetworkBook.sketch()..current.draw(line(1));
    sync.changed(less);
    await sync.flush();
    expect((sync.tooLarge, told, server.saves), (false, 2, 1));
    // Back to what the account has, there is nothing to send or to say.
    sync.changed(book);
    await sync.flush();
    expect(sync.tooLarge, isTrue);
    sync.changed(less);
    await sync.flush();
    expect((sync.tooLarge, server.saves), (false, 1));
  });

  test('what the learner drew on a diagram replaces the bare one', () async {
    final diagram = TutorDiagram.parse({
      'title': 'Ramp',
      'description': 'A ramp slopes up to the right.',
      'lines': [
        {'x1': 0, 'y1': 0, 'x2': 80, 'y2': 40},
      ],
      'labels': <Object>[],
    })!;
    final mac = device(), phone = device();
    final onMac = NetworkBook.sketch()..illustrate(1, diagram);
    await draw(mac, onMac, 7);
    // The phone puts the diagram there itself before it hears of the Mac.
    final onPhone = NetworkBook.sketch()..illustrate(1, diagram);
    await open(phone, onPhone);
    expect(onPhone.takes, hasLength(1));
    expect(drawn(onPhone), drawn(onMac));
    expect(onPhone.illustrate(1, diagram), isFalse);
  });

  test('what was drawn offline is sent when the lesson opens again', () async {
    final book = NetworkBook.sketch();
    server.offline = true;
    await draw(device(), book, 1);
    expect(server.saved, isNull);
    server.offline = false;
    await open(device(), NetworkBook.restore(book.save()));
    expect(drawn(NetworkBook.restore(server.saved!.book)), [
      [1],
    ]);
  });

  test('without room for both, each device keeps its own', () async {
    final mac = device(), phone = device();
    final onMac = NetworkBook.sketch(), onPhone = NetworkBook.sketch();
    await draw(mac, onMac, 1);
    for (var i = 0; i < 32; i++) {
      if (i > 0) onPhone.newSketch();
      onPhone.current.draw(line(i + 50));
    }
    final before = drawn(onPhone);
    final theirs = await phone.pull(onPhone);
    expect(phone.merge(onPhone, theirs!), isFalse);
    expect(drawn(onPhone), before);
    expect(drawn(NetworkBook.restore(server.saved!.book)), [
      [1],
    ]);
  });

  test('a drawing this app cannot read is left alone', () async {
    server.saved = (revision: 4, book: '{"version":9}');
    final phone = device();
    final book = NetworkBook.sketch();
    await open(phone, book);
    await draw(phone, book, 1);
    expect(server.saved, (revision: 4, book: '{"version":9}'));
  });

  test('signing out leaves only what the account does not have', () async {
    const storage = FlutterSecureStorage();
    final auth = Auth(
      MockClient((_) async => http.Response('', 500)),
      site: Uri.parse('https://example.test'),
      deployment: Uri.parse('https://example.test'),
    );
    final mine = SceneDrafts(auth, 'me', server);
    final sent = NetworkBook.sketch()..current.draw(line(1));
    final kept = mine.network('sent');
    await kept.write(sent);
    await draw(kept.sync!(kept.agree), sent, 2);
    await kept.write(sent);
    await mine
        .network('unsent')
        .write(NetworkBook.sketch()..current.draw(line(3)));
    await mine.network('blank').write(NetworkBook.sketch());
    // Erased here, while the account still has the line.
    final erased = NetworkBook.sketch()..agreed = sent.agreed;
    await mine.network('erased').write(erased);
    await SceneDrafts(auth, 'me2', server).network('sent').write(sent);
    await mine.forgetAll();
    final left = (await storage.readAll()).keys.toList();
    expect(left, hasLength(3));
    expect(left, contains(contains('"me","erased"')));
    expect(left, contains(contains('"me","unsent"')));
    expect(left, contains(contains('"me2","sent"')));
  });

  group('on the canvas', () {
    Future<void> show(WidgetTester t, String name) async {
      t.view
        ..physicalSize = const Size(1000, 700)
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          home: NetworkLesson(
            key: ValueKey(name),
            inLesson: true,
            leave: () {},
            store: NetworkDraft(
              const FlutterSecureStorage(),
              name,
              sync: (agree) => DrawingSync(server, 'thread', agree),
            ),
          ),
        ),
      );
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 20));
      }
    }

    NetworkBook book(WidgetTester t) =>
        t.state<NetworkLessonState>(find.byType(NetworkLesson)).book!;
    Finder surface() => find.byType(DeskSurface);

    testWidgets('a stroke is there when the lesson opens elsewhere', (t) async {
      await show(t, 'mac');
      await t.drag(surface(), const Offset(120, 40));
      await t.pump(DrawingSync.pause);
      await t.pump();
      expect(server.saved, isNotNull);
      await show(t, 'phone');
      expect(book(t).current.ink, hasLength(1));
      await t.pump(const Duration(seconds: 3));
    });

    testWidgets('replacing a damaged copy brings back the account’s', (
      t,
    ) async {
      final mac = NetworkBook.sketch()..current.draw(line(1));
      server.saved = (revision: 3, book: mac.save(shared: true));
      FlutterSecureStorage.setMockInitialValues({'phone': '{"version":'});
      await show(t, 'phone');
      await t.tap(find.text('Back up & replace'));
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 20));
      }
      expect(drawn(book(t)), [
        [1],
      ]);
      await t.pump(const Duration(seconds: 3));
      await t.pump();
      expect(drawn(NetworkBook.restore(server.saved!.book)), [
        [1],
      ]);
    });

    testWidgets('it appears without turning the page', (t) async {
      final slow = server.slow = Completer();
      final mac = NetworkBook.sketch()..current.draw(line(1));
      server.saved = (revision: 1, book: mac.save());
      await show(t, 'phone');
      expect(t.widget<DeskSurface>(surface()).take.ink, isEmpty);
      slow.complete();
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 20));
        expect(surface(), findsOneWidget);
      }
      expect(t.widget<DeskSurface>(surface()).take.ink, hasLength(1));
      // It takes strokes like any other page.
      await t.drag(surface(), const Offset(90, 50));
      await t.pump();
      expect(book(t).current.ink, hasLength(2));
      await t.pump(const Duration(seconds: 3));
    });

    testWidgets('it never arrives under a pen', (t) async {
      final slow = server.slow = Completer();
      final mac = NetworkBook.sketch()..current.draw(line(1));
      server.saved = (revision: 1, book: mac.save());
      await show(t, 'phone');
      // The question is on the page too, so it does not wait for the server.
      expect(surface(), findsOneWidget);
      final page = t.widget<DeskSurface>(surface()).take;
      final pen = await t.startGesture(
        t.getCenter(surface()),
        kind: PointerDeviceKind.stylus,
      );
      await pen.moveBy(const Offset(40, 10));
      slow.complete();
      await t.pump();
      await t.pump();
      await pen.moveBy(const Offset(40, 10));
      await t.pump();
      expect(t.widget<DeskSurface>(surface()).take, page);
      expect(book(t).takes, hasLength(1));
      await pen.up();
      await t.pump();
      await t.pump();
      expect(book(t).current, page);
      expect(page.ink, hasLength(1));
      expect(book(t).takes, hasLength(2));
      await t.pump(const Duration(seconds: 3));
      await t.pump();
      expect(NetworkBook.restore(server.saved!.book).takes, hasLength(2));
    });
  });
}
