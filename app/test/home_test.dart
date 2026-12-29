import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learner/auth.dart';
import 'package:learner/lessons.dart';
import 'package:learner/main.dart';
import 'package:learner_ui/history.dart';
import 'package:learner_ui/home.dart';
import 'package:learner_ui/lesson.dart';
import 'package:material_ui/material_ui.dart';

import 'connection_pump.dart';
import 'connection_test.dart' show Server, LessonFixture, session;

const greeting = (
  speaker: Speaker.tutor,
  text: 'What are you studying?',
  order: 0,
  step: 1,
  activity: null,
  question: null,
  picture: null,
  material: null,
  streaming: false,
);
const plan = (
  id: 'v1',
  pick: (title: 'Averages', why: 'Compare samples.'),
  scope: 'Two samples',
  minutes: 15,
  alternatives: [(title: 'Plots', why: 'See the spread.')],
);

class Tutor extends LessonFixture {
  late Lessons client;
  @override
  Future<LessonPage> list(String? cursor) => client.list(cursor);

  final removed = <String>[];
  final renamed = <(String, String)>[];
  final searches = <String, Completer<List<RecentLesson>>>{};
  Object? renaming;

  @override
  Future<void> rename(String threadId, String name) async {
    if (renaming case final error?) throw error;
    renamed.add((threadId, name));
  }

  @override
  Future<List<RecentLesson>> search(String words) =>
      (searches[words] = Completer()).future;

  Exception? removal;
  @override
  Future<void> remove(String threadId) async {
    if (removal case final error?) throw error;
    removed.add(threadId);
  }

  RecentLesson? last;
  @override
  Future<RecentLesson?> newest() async => last;

  final opens = <(String, String)>[];
  final starts = <(String, String)>[];
  final sends = <String>[];
  final retries = <String>[];
  Exception? retryError;
  @override
  Future<void> retryReply(String threadId, {required bool home}) async {
    expect(home, isTrue);
    retries.add(threadId);
    if (retryError case final error?) throw error;
  }

  int stops = 0;
  @override
  Future<void> stopReply(
    String threadId, {
    required bool home,
    required int order,
  }) async {
    expect(home, isTrue);
    stops++;
  }

  /// Holds back the answer to a message on its way.
  Completer<void>? sending;

  late ValueChanged<Proposal?> next;
  late StreamController<List<Turn>> home;
  Exception? failure;
  LessonRejection? refusal;
  bool lost = false;
  int watches = 0;

  @override
  Future<String> openHome(String provider, String visitKey) async {
    opens.add((provider, visitKey));
    if (lost) throw AuthFailure.unavailable;
    return 'home';
  }

  @override
  Stream<List<Turn>> watchHome(
    String threadId,
    ValueChanged<Proposal?> onNext,
  ) {
    watches++;
    next = onNext;
    home = StreamController(onCancel: () async {});
    home.add([greeting]);
    return home.stream;
  }

  @override
  Future<void> sendHome(
    String threadId,
    String text, {
    String? picture,
    List<String> recordings = const [],
  }) async {
    sends.add(text);
    if (refusal case final reason?) throw reason;
    await sending?.future;
    home.add([
      greeting,
      (
        speaker: Speaker.learner,
        text: text,
        order: sends.length,
        step: 0,
        activity: null,
        question: null,
        picture: null,
        material: null,
        streaming: false,
      ),
      (
        speaker: Speaker.tutor,
        text: 'Try this.',
        order: sends.length,
        step: 1,
        activity: null,
        question: null,
        picture: null,
        material: null,
        streaming: false,
      ),
    ]);
  }

  @override
  Future<String> startLesson(String threadId, String proposalId) async {
    starts.add((threadId, proposalId));
    if (failure case final error?) throw error;
    return 'lesson';
  }
}

void main() {
  late Server server;
  late Tutor tutor;
  late DateTime now;
  setUp(() {
    now = DateTime.utc(2026, 1, 1);
    FlutterSecureStorage.setMockInitialValues({...session});
    server = Server()
      ..keys = [
        {'provider': 'openai', 'hint': '1234'},
      ];
    tutor = Tutor()..client = Lessons(server.auth);
  });

  Future<void> tap(WidgetTester t, String label) async {
    if (label == 'History') {
      await t.tap(find.byKey(const ValueKey('Notebook')));
      await t.pumpThroughConnection();
    }
    final button = find.text(label);
    await t.ensureVisible(button);
    await t.tap(button);
    await t.pumpThroughConnection();
  }

  Future<void> restart(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(
      Learner(auth: server.auth, lessons: tutor, now: () => now),
    );
    await t.pumpThroughConnection();
  }

  Future<void> openTutor(WidgetTester t) async {
    await restart(t);
    expect(find.byType(TutorChoice), findsNothing);
    expect(tutor.opens.first.$1, 'openai');
  }

  Future<void> hide(WidgetTester t) async {
    final change = t.binding.handleAppLifecycleStateChanged;
    change(AppLifecycleState.inactive);
    change(AppLifecycleState.hidden);
    change(AppLifecycleState.paused);
    await t.pumpThroughConnection();
  }

  Future<void> resume(WidgetTester t) async {
    final change = t.binding.handleAppLifecycleStateChanged;
    change(AppLifecycleState.hidden);
    change(AppLifecycleState.inactive);
    change(AppLifecycleState.resumed);
    await t.pumpThroughConnection();
  }

  testWidgets('an expired visit never opens behind connection settings', (
    t,
  ) async {
    await openTutor(t);
    await t.openConnections();
    await hide(t);
    now = now.add(const Duration(hours: 1));
    await resume(t);
    expect(tutor.opens, hasLength(1));
    await tap(t, 'Back to tutor');
    expect(tutor.opens, hasLength(2));
  });

  testWidgets('managing connections keeps the same chat and draft', (t) async {
    await openTutor(t);
    await t.enterText(find.byType(TextField), 'Keep this draft');
    await t.openConnections();
    await tap(t, 'Back to tutor');
    expect(find.text('Keep this draft'), findsOneWidget);
    expect(tutor.watches, 1);
    expect(tutor.opens, hasLength(1));
    expect(find.byTooltip('Add a picture or text'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('Notebook')));
    await t.pumpThroughConnection();
    for (final section in ['History', 'Library', 'Memory']) {
      expect(find.text(section), findsOneWidget);
    }
  });

  testWidgets('removing the key of an open chat never traps or closes it', (
    t,
  ) async {
    await openTutor(t);
    final chat = t.state(find.byType(HomeStage));
    await t.enterText(find.byType(TextField), 'Keep this draft');
    await t.openConnections();
    await tap(t, 'Remove');
    await tap(t, 'Remove key');
    expect(server.keys, isEmpty);
    await tap(t, 'Back to tutor');
    expect(t.state(find.byType(HomeStage)), same(chat));
    expect(find.text('Keep this draft'), findsOneWidget);
    expect(tutor.opens, hasLength(1));
  });

  testWidgets('a failed refresh keeps the known connections and the chat', (
    t,
  ) async {
    await openTutor(t);
    await t.enterText(find.byType(TextField), 'Keep this draft');
    server.offline = true;
    await t.openConnections();
    expect(find.text('My OpenAI key'), findsOneWidget);
    expect(find.text('In this chat'), findsOneWidget);
    server.offline = false;
    await tap(t, 'Refresh connections');
    expect(find.text('Refresh connections'), findsNothing);
    for (var i = 0; i < 12; i++) {
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.pump();
      final focused = FocusManager.instance.primaryFocus!.context!;
      expect(focused.findAncestorWidgetOfExactType<HomeStage>(), isNull);
    }
    await tap(t, 'Back to tutor');
    expect(find.text('Keep this draft'), findsOneWidget);
    expect(tutor.opens, hasLength(1));
  });

  testWidgets('settings opened from the connection choice return to it', (
    t,
  ) async {
    server.keys.add({'provider': 'google', 'hint': '1234'});
    await restart(t);
    await tap(t, 'Connections');
    expect(find.byType(TutorChoice), findsNothing);
    expect(find.text('Use this connection'), findsNWidgets(2));
    await tap(t, 'Back to tutor');
    expect(find.byType(TutorChoice), findsOneWidget);
    expect(tutor.opens, isEmpty);
    await tap(t, 'Connections');
    await t.tap(find.bySemanticsLabel('Use My Google key'));
    await t.pumpThroughConnection();
    expect(tutor.opens.single.$1, 'google');
  });

  testWidgets('a different payer opens a fresh chat only after confirmation', (
    t,
  ) async {
    await openTutor(t);
    server.keys.add({'provider': 'google', 'hint': '1234'});
    await restart(t);
    await t.enterText(find.byType(TextField), 'Keep until confirmed');
    for (final action in ['Cancel', 'Start new chat']) {
      await t.tap(find.byKey(const ValueKey('Connections')));
      await t.pumpThroughConnection();
      await tap(t, 'My Google key');
      expect(tutor.opens, hasLength(2));
      await tap(t, action);
      if (action == 'Cancel') {
        expect(find.text('Keep until confirmed'), findsOneWidget);
        expect(tutor.opens, hasLength(2));
      }
    }
    expect(tutor.opens, hasLength(3));
    expect(tutor.opens.last.$1, 'google');
    expect(tutor.opens.last.$2, isNot(tutor.opens.first.$2));
    expect(find.text('Keep until confirmed'), findsNothing);
  });

  final first = {
    'threadId': 'original',
    'preview': 'Dot plots',
    'provider': 'trial',
    'lastActivityAt': 1767225600000.0,
  };

  testWidgets('browsing history keeps the same conversation and draft', (
    t,
  ) async {
    server.pages.add(([first], true, 'end'));
    await openTutor(t);
    final chat = t.state(find.byType(HomeStage));
    await t.enterText(find.byType(TextField), 'Check the second example');
    await tap(t, 'History');
    expect(find.text('Resume lesson'), findsOneWidget);
    expect(find.text('Pick up a previous lesson'), findsNothing);
    expect(find.byType(HomeStage), findsNothing);
    await tap(t, 'Home');
    expect(t.state(find.byType(HomeStage)), same(chat));
    expect(find.text('Check the second example'), findsOneWidget);
    expect(tutor.watches, 1);
  });

  testWidgets('the last lesson can be picked up again from Home', (t) async {
    tutor.last = (
      threadId: 'original',
      provider: 'openai',
      lastActivityAt: now,
      preview: 'Router entries',
      finished: false,
    );
    await openTutor(t);
    expect(find.text('Router entries'), findsOneWidget);
    await tap(t, 'Resume lesson');
    expect(tutor.calls, ['watch original']);
    expect(find.text('Router entries'), findsOneWidget);
    await t.tap(find.byTooltip('Leave lesson'));
    await t.pumpThroughConnection();
    expect(find.text('Resume lesson'), findsOneWidget);
    expect(find.byType(LessonStage), findsNothing);
  });

  testWidgets('an unsent reply is still there after resuming a lesson', (
    t,
  ) async {
    tutor.last = (
      threadId: 'original',
      provider: 'openai',
      lastActivityAt: now,
      preview: 'Router entries',
      finished: false,
    );
    await openTutor(t);
    await t.enterText(find.byType(TextField), 'Keep this draft');
    await tap(t, 'Resume lesson');
    await t.tap(find.byTooltip('Leave lesson'));
    await t.pumpThroughConnection();
    expect(find.text('Keep this draft'), findsOneWidget);
  });

  testWidgets('writing on Home for more than an hour is not being away', (
    t,
  ) async {
    await openTutor(t);
    now = now.add(const Duration(minutes: 90));
    await t.enterText(find.byType(TextField), 'Still thinking');
    await t.pump(const Duration(seconds: 2));
    await t.pumpThroughConnection();
    await t.pumpWidget(const SizedBox());
    now = now.add(const Duration(minutes: 1));
    await openTutor(t);
    expect(find.text('Still thinking'), findsOneWidget);
    expect(tutor.opens.toSet(), hasLength(1));
  });

  testWidgets('an unsent message is still there after the app was closed', (
    t,
  ) async {
    await openTutor(t);
    await t.enterText(find.byType(TextField), 'Keep this draft');
    await t.pump(const Duration(seconds: 2));
    await t.pumpWidget(const SizedBox());
    await openTutor(t);
    expect(find.text('Keep this draft'), findsOneWidget);
    expect(tutor.sends, isEmpty);
    await t.enterText(find.byType(TextField), 'Changed just before leaving');
    await t.openConnections();
    await tap(t, 'Sign out');
    await t.pump(const Duration(seconds: 3));
    expect(await server.auth.storage.readAll(), isEmpty);
  });

  testWidgets('coming back to the app looks again for the last lesson', (
    t,
  ) async {
    await openTutor(t);
    expect(find.text('Resume lesson'), findsNothing);
    tutor.last = (
      threadId: 'original',
      provider: 'openai',
      lastActivityAt: now,
      preview: 'Router entries',
      finished: false,
    );
    await hide(t);
    await resume(t);
    expect(find.text('Resume lesson'), findsOneWidget);
  });

  testWidgets('a finished lesson does not hide an older unfinished one', (
    t,
  ) async {
    server.pages.add((
      [
        {...first, 'threadId': 'newer', 'finished': true},
        first,
      ],
      true,
      'end',
    ));
    final found = await t.runAsync(tutor.client.newest);
    expect(found?.threadId, 'original');
  });

  testWidgets('the resume line fits a small phone with large text', (t) async {
    t.view
      ..physicalSize = const Size(320, 568)
      ..devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    tutor.last = (
      threadId: 'original',
      provider: 'openai',
      lastActivityAt: now,
      preview: 'How a router forgets its entries',
      finished: false,
    );
    await openTutor(t);
    expect(find.text('Resume lesson'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  for (final size in [const Size(320, 568), const Size(1280, 800)]) {
    testWidgets(
      'History resumes with the original payer and returns home at $size',
      (t) async {
        await t.binding.setSurfaceSize(size);
        addTearDown(() => t.binding.setSurfaceSize(null));
        server.pages.addAll([
          ([], false, 'a'),
          ([first], false, 'b'),
          ([first], false, 'c'),
          ([], false, 'd'),
          (
            [
              {...first, 'threadId': 'other', 'preview': null},
            ],
            true,
            'end',
          ),
        ]);
        await openTutor(t);
        expect(server.cursors, isEmpty);
        await tap(t, 'History');
        expect(find.text(greeting.text), findsNothing);
        await t.ensureVisible(find.text('Show older lessons'));
        await t.pump();
        await tap(t, 'Show older lessons');
        expect(server.cursors, [null, 'a', 'b', 'c', 'd']);
        expect(find.text('Dot plots'), findsOneWidget);
        expect(find.text('Untitled lesson'), findsOneWidget);
        expect(find.text('Show older lessons'), findsNothing);
        await tap(t, 'Dot plots');
        expect(tutor.home.hasListener, isFalse);
        expect(tutor.calls, ['watch original']);
        expect(tutor.starts, isEmpty);
        expect(tutor.sends, isEmpty);
        expect(find.byTooltip('Study credit'), findsOneWidget);
        expect(await server.auth.activeLesson('sam'), (
          provider: 'trial',
          threadId: 'original',
          tutorFirst: true,
          title: 'Dot plots',
        ));
        await restart(t);
        expect(tutor.calls, ['watch original', 'watch original']);
        await t.tap(find.byTooltip('Leave lesson'));
        await t.pumpThroughConnection();
        expect(tutor.opens, [tutor.opens.first, tutor.opens.first]);
        expect(find.text(greeting.text), findsOneWidget);
        expect(await server.auth.activeLesson('sam'), isNull);
      },
    );
  }

  testWidgets(
    'missing list endpoint recovers in place and preserves the home draft',
    (t) async {
      await openTutor(t);
      await t.enterText(find.byType(TextField), 'unfinished');
      await tap(t, 'History');
      expect(find.text('Recent lessons are unavailable.'), findsOneWidget);
      server.pages.add(([], true, 'end'));
      await tap(t, 'Try again');
      expect(find.textContaining('Start a lesson on Home'), findsOneWidget);
      await tap(t, 'Home');
      expect(find.text('unfinished'), findsOneWidget);
      expect(tutor.opens, hasLength(1));
    },
  );

  testWidgets('failed continuation keeps rows and retries the same cursor', (
    t,
  ) async {
    server.pages.add(([first], false, 'more'));
    await openTutor(t);
    await tap(t, 'History');
    await tap(t, 'Show older lessons');
    expect(find.text('Dot plots'), findsOneWidget);
    server.pages.add(([], true, 'end'));
    await tap(t, 'Try again');
    expect(server.cursors, [null, 'more', 'more']);
    expect(find.text('Dot plots'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
    await t.binding.handlePopRoute();
    await t.pumpThroughConnection();
    expect(find.text(greeting.text), findsOneWidget);
  });

  testWidgets('a session that ends takes the question about a lesson along', (
    t,
  ) async {
    server.pages.add(([first], true, 'end'));
    await openTutor(t);
    await tap(t, 'History');
    await t.tap(find.byTooltip('More options for Dot plots'));
    await t.pumpThroughConnection();
    await tap(t, 'Delete lesson');
    expect(find.text('Delete this lesson?'), findsOneWidget);
    tutor.home.addError(AuthFailure.expired);
    await t.pumpThroughConnection();
    expect(find.text('Delete this lesson?'), findsNothing);
    expect(find.text('Send code'), findsOneWidget);
    expect(tutor.removed, isEmpty);
  });

  testWidgets('deleting the last lesson on a page shows the older ones', (
    t,
  ) async {
    server.pages.addAll([
      ([first], false, 'more'),
      (
        [
          {...first, 'threadId': 'older', 'preview': 'Box plots'},
        ],
        true,
        'end',
      ),
    ]);
    await openTutor(t);
    await tap(t, 'History');
    await t.tap(find.byTooltip('More options for Dot plots'));
    await t.pumpThroughConnection();
    await tap(t, 'Delete lesson');
    await tap(t, 'Delete lesson');
    expect(find.text('Dot plots'), findsNothing);
    expect(find.text('Box plots'), findsOneWidget);
  });

  testWidgets('a lesson can be found by name, renamed and deleted there', (
    t,
  ) async {
    server.pages.add(([first], false, 'more'));
    RecentLesson lesson(String id, String name) => (
      threadId: id,
      provider: 'openai',
      lastActivityAt: now,
      preview: name,
      finished: false,
    );
    await openTutor(t);
    await tap(t, 'History');
    final field = find.widgetWithText(TextField, 'Search by lesson name');
    await t.enterText(field, 'bo');
    await t.pump(const Duration(milliseconds: 100));
    await t.enterText(field, 'box ');
    await t.pumpThroughConnection();
    // Only what they stopped at is looked for.
    expect(tutor.searches.keys, ['box']);
    tutor.searches['box']!.complete([
      lesson('older', 'Box plots'),
      lesson('oldest', 'Box kites'),
    ]);
    await t.pumpThroughConnection();
    expect(find.text('Dot plots'), findsNothing);
    expect(find.text('Resume lesson'), findsNothing);

    await t.tap(find.byTooltip('More options for Box plots'));
    await t.pumpThroughConnection();
    await tap(t, 'Rename lesson');
    final name = find.widgetWithText(TextField, 'Lesson name');
    await t.enterText(name, 'a' * 121);
    await tap(t, 'Save');
    expect(find.text('Use 120 characters or fewer.'), findsOneWidget);
    await t.enterText(name, ' Quartiles  and medians ');
    tutor.renaming = AuthFailure.unavailable;
    await tap(t, 'Save');
    expect(find.textContaining('couldn’t save the new name'), findsOneWidget);
    tutor.renaming = null;
    await tap(t, 'Save');
    expect(tutor.renamed, [('older', 'Quartiles and medians')]);
    expect(find.text('Quartiles and medians'), findsOneWidget);
    expect(find.text('Box plots'), findsNothing);

    await t.tap(find.byTooltip('More options for Box kites'));
    await t.pumpThroughConnection();
    await tap(t, 'Delete lesson');
    await tap(t, 'Delete lesson');
    expect(find.text('Box kites'), findsNothing);

    // A lesson deleted while new words are looked up does not come back.
    await t.enterText(field, 'quart');
    await t.pumpThroughConnection();
    final late = tutor.searches['quart']!;
    await t.tap(find.byTooltip('More options for Quartiles and medians'));
    await t.pumpThroughConnection();
    await tap(t, 'Delete lesson');
    await tap(t, 'Delete lesson');
    late.complete([lesson('older', 'Quartiles and medians')]);
    await t.pumpThroughConnection();
    expect(find.text('Quartiles and medians'), findsNothing);
    tutor.searches['quart']!.complete([]);
    await t.pumpThroughConnection();
    expect(find.textContaining('No lessons found for'), findsOneWidget);

    await t.enterText(field, 'whales');
    await t.pumpThroughConnection();
    // Nothing is known about these words yet.
    expect(find.textContaining('No lessons found for'), findsNothing);
    tutor.searches['whales']!.completeError(AuthFailure.unavailable);
    await t.pumpThroughConnection();
    expect(find.textContaining('couldn’t search'), findsOneWidget);
    await tap(t, 'Try again');
    tutor.searches['whales']!.complete([]);
    await t.pumpThroughConnection();
    expect(find.text('No lessons found for “whales”.'), findsOneWidget);
    await t.tap(find.byTooltip('Clear search'));
    await t.pumpThroughConnection();
    expect(find.text('Dot plots'), findsOneWidget);
  });

  testWidgets('a lesson is deleted only after a clear yes', (t) async {
    server.pages.add((
      [
        first,
        {...first, 'threadId': 'second', 'preview': 'Box plots'},
      ],
      true,
      'end',
    ));
    tutor.last = (
      threadId: 'original',
      provider: 'openai',
      lastActivityAt: now,
      preview: 'Dot plots',
      finished: false,
    );
    await openTutor(t);
    final storage = server.auth.storage;
    const drawings = 'original"].network';
    final key =
        'flawlezz.scene.${jsonEncode([server.auth.site.origin, server.auth.deployment.origin, 'sam', 'original'])}.network';
    expect(key, endsWith(drawings));
    await storage.write(key: key, value: 'ink');
    await storage.write(key: '$key.recovery.1', value: 'old ink');
    await tap(t, 'History');
    Future<void> ask() async {
      await t.tap(find.byTooltip('More options for Dot plots'));
      await t.pumpThroughConnection();
      await tap(t, 'Delete lesson');
      expect(find.text('Delete this lesson?'), findsOneWidget);
    }

    await ask();
    await tap(t, 'Keep it');
    expect(tutor.removed, isEmpty);
    expect(find.text('Dot plots'), findsOneWidget);

    await ask();
    tutor.removal = AuthFailure.unavailable;
    await tap(t, 'Delete lesson');
    expect(find.textContaining('We lost the connection'), findsOneWidget);
    tutor
      ..removal = null
      ..last = null;
    await tap(t, 'Delete lesson');
    expect(tutor.removed, ['original']);
    expect(find.text('Delete this lesson?'), findsNothing);
    expect(find.text('Lesson deleted.'), findsOneWidget);
    expect(find.text('Dot plots'), findsNothing);
    expect(find.text('Box plots'), findsOneWidget);
    expect(await storage.read(key: key), isNull);
    expect(await storage.read(key: '$key.recovery.1'), isNull);
    await tap(t, 'Home');
    expect(find.text('Dot plots'), findsNothing);
  });

  testWidgets('expiry during pagination removes all history and visit data', (
    t,
  ) async {
    server.pages.add(([first], false, 'more'));
    await openTutor(t);
    await tap(t, 'History');
    server.reject = 560;
    await tap(t, 'Show older lessons');
    expect(find.text('Send code'), findsOneWidget);
    expect(find.text('Dot plots'), findsNothing);
    expect(tutor.home.hasListener, isFalse);
    expect(await server.auth.storage.readAll(), isEmpty);
  });

  testWidgets('a different account cannot restore the selected lesson', (
    t,
  ) async {
    server.pages.add(([first], true, 'end'));
    await openTutor(t);
    await tap(t, 'History');
    await tap(t, 'Dot plots');
    server.id = 'alex';
    await restart(t);
    expect(tutor.calls, ['watch original']);
    expect(find.text('My OpenAI key'), findsOneWidget);
    expect(await server.auth.activeLesson('alex'), isNull);
  });

  testWidgets('History says when in the words of a person', (t) async {
    final now = DateTime.now();
    Map<String, Object?> at(String id, int daysAgo) => {
      ...first,
      'threadId': id,
      'preview': id,
      'lastActivityAt': DateTime(
        now.year,
        now.month,
        now.day - daysAgo,
        14,
        5,
      ).millisecondsSinceEpoch,
    };
    server.pages.add(([at('a', 0), at('b', 1), at('c', 3)], true, 'end'));
    await openTutor(t);
    await tap(t, 'History');
    expect(find.text('Today, 2:05 PM'), findsOneWidget);
    expect(find.text('Yesterday, 2:05 PM'), findsOneWidget);
    expect(
      find.textContaining(
        RegExp(r'^(Mon|Tues|Wednes|Thurs|Fri|Satur|Sun)day$'),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'a repeated cursor stops and can recover without duplicating rows',
    (t) async {
      server.pages.addAll([
        ([first], false, 'a'),
        ([], false, 'a'),
        ([first], true, 'end'),
      ]);
      await openTutor(t);
      await tap(t, 'History');
      await tap(t, 'Show older lessons');
      expect(server.cursors, [null, 'a']);
      await tap(t, 'Try again');
      expect(find.text('Dot plots'), findsOneWidget);
      expect(find.text('Try again'), findsNothing);
    },
  );

  testWidgets(
    'an inaccessible thread clears the resume reference and returns home',
    (t) async {
      server.pages.add(([first], true, 'end'));
      await openTutor(t);
      await tap(t, 'History');
      await tap(t, 'Dot plots');
      tutor.feed.addError(LessonFailure.inaccessible);
      await t.pumpThroughConnection();
      expect(tutor.calls, ['watch original']);
      expect(await server.auth.activeLesson('sam'), isNull);
      expect(tutor.opens.toSet(), hasLength(1));
      expect(find.text(greeting.text), findsOneWidget);
    },
  );

  testWidgets(
    'tutor opens, learner revises, Start only watches the committed lesson',
    (t) async {
      await openTutor(t);
      expect(find.text(greeting.text), findsOneWidget);
      await t.enterText(find.byType(TextField), 'Stats');
      await t.pump();
      await tap(t, 'Send');
      tutor.next(plan);
      await t.pumpThroughConnection();
      expect(find.text('15 min'), findsOneWidget);
      final alternative = find.textContaining('Plots', findRichText: true).last;
      await t.ensureVisible(alternative);
      await t.tap(alternative);
      await t.pumpThroughConnection();
      expect(tutor.sends, ['Stats', 'Suggest a lesson about Plots.']);
      expect(tutor.starts, isEmpty);
      tutor.next((
        id: 'v2',
        pick: plan.alternatives.first,
        scope: null,
        minutes: null,
        alternatives: [],
      ));
      await t.pumpThroughConnection();
      await t.tap(find.text('Start'));
      await t.tap(find.text('Start'));
      await t.pumpThroughConnection();
      expect(tutor.starts, [('home', 'v2')]);
      expect(tutor.calls, ['watch lesson']);
      expect(find.text('Your message'), findsNothing);
      tutor.feed.add([greeting]);
      await t.pumpThroughConnection();
      expect(find.text(greeting.text), findsOneWidget);
      expect(find.text('Your answer'), findsOneWidget);
      now = now.add(const Duration(days: 2));
      await restart(t);
      expect(tutor.calls, ['watch lesson', 'watch lesson']);
      expect(tutor.opens, hasLength(1));
      expect(tutor.watches, 1);
    },
  );

  testWidgets('retry the greeting only by request and keep the original home', (
    t,
  ) async {
    await openTutor(t);
    tutor.home.add([]);
    tutor.home.addError(ReplyFailure.refused);
    await t.pumpThroughConnection();
    expect(tutor.retries, isEmpty);
    await tap(t, 'Try again');
    expect(tutor.retries, ['home']);
    expect(tutor.sends, isEmpty);
    expect(tutor.opens, hasLength(1));
    expect(find.text(greeting.text), findsOneWidget);
  });

  testWidgets('shortening a lesson asks first and preserves an unsent draft', (
    t,
  ) async {
    await openTutor(t);
    tutor.next(plan);
    await t.pumpThroughConnection();
    await t.enterText(find.byType(TextField), 'My own plan');
    await t.pump();
    await tap(t, 'Make it 5 minutes');
    expect(tutor.sends, isEmpty);
    expect(find.text('My own plan'), findsOneWidget);
    await t.enterText(find.byType(TextField), '');
    await t.pump();
    await tap(t, 'Make it 5 minutes');
    expect(tutor.sends, ['Can we do this in 5 minutes?']);
    expect(tutor.starts, isEmpty);
    tutor.next((
      id: 'short',
      pick: plan.pick,
      minutes: 5,
      scope: null,
      alternatives: [],
    ));
    await t.pumpThroughConnection();
    expect(find.text('Make it 5 minutes'), findsNothing);
    await tap(t, 'Start');
    expect(tutor.starts, [('home', 'short')]);
  });

  testWidgets(
    'restart retries only the original pending pair after an ambiguous Start',
    (t) async {
      await openTutor(t);
      tutor.failure = AuthFailure.unavailable;
      tutor.next(plan);
      await t.pumpThroughConnection();
      await tap(t, 'Start');
      await restart(t);
      expect(tutor.opens, hasLength(1));
      tutor.failure = null;
      await tap(t, 'Try again');
      expect(tutor.starts, [('home', 'v1'), ('home', 'v1')]);
      expect(tutor.calls, ['watch lesson']);
    },
  );

  testWidgets(
    'leaving a started lesson reuses the visit and retires its Start',
    (t) async {
      await openTutor(t);
      tutor.next(plan);
      await t.pumpThroughConnection();
      await tap(t, 'Start');
      await t.tap(find.byTooltip('Leave lesson'));
      await t.pumpThroughConnection();
      tutor.next(plan);
      await t.pumpThroughConnection();
      expect(tutor.opens.toSet(), hasLength(1));
      expect(find.text('Start'), findsNothing);
      expect(await server.auth.activeLesson('sam'), isNull);
      expect((await server.auth.homeVisit('sam'))!.pending, isNull);
    },
  );

  testWidgets('a finished lesson comes home to a new conversation', (t) async {
    t.view
      ..physicalSize = const Size(1200, 750)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await openTutor(t);
    tutor.next(plan);
    await t.pumpThroughConnection();
    await tap(t, 'Start');
    tutor.feed.add([
      greeting,
      (
        speaker: Speaker.learner,
        text: 'The spread',
        order: 1,
        step: 0,
        activity: null,
        question: null,
        picture: null,
        material: null,
        streaming: false,
      ),
      (
        speaker: Speaker.tutor,
        text: 'Why?',
        order: 1,
        step: 1,
        activity: null,
        question: null,
        picture: null,
        material: null,
        streaming: false,
      ),
    ]);
    await t.pumpThroughConnection();
    await tap(t, 'Wrap up');
    await tap(t, 'Finish lesson');
    await t.pumpThroughConnection();
    expect(tutor.calls, contains('finish lesson'));
    expect(tutor.opens.map((o) => o.$1), ['openai', 'openai']);
    expect(tutor.opens.toSet(), hasLength(2));
    expect(await server.auth.activeLesson('sam'), isNull);
  });

  testWidgets(
    'unversioned plans keep chat and direct entry available without Start',
    (t) async {
      await openTutor(t);
      tutor.next((
        id: null,
        pick: plan.pick,
        scope: null,
        minutes: 15,
        alternatives: plan.alternatives,
      ));
      await t.pumpThroughConnection();
      expect(find.text('Averages'), findsOneWidget);
      expect(find.text('Start'), findsNothing);
      await tap(t, 'Start without a plan');
      expect(find.text('Your message'), findsOneWidget);
      expect(tutor.starts, isEmpty);
      expect(tutor.calls, isEmpty);
    },
  );

  testWidgets(
    'home expiry clears the visit and stops watching before sign-in',
    (t) async {
      await openTutor(t);
      tutor.home.addError(AuthFailure.expired);
      await t.pumpThroughConnection();
      expect(find.text('Send code'), findsOneWidget);
      expect(tutor.home.hasListener, isFalse);
      expect(await server.auth.storage.readAll(), isEmpty);
    },
  );

  testWidgets(
    'a rejected Start keeps its payer and never starts a manual lesson',
    (t) async {
      await openTutor(t);
      tutor.failure = LessonRejection.missingKey;
      tutor.next(plan);
      await t.pumpThroughConnection();
      await tap(t, 'Start');
      expect(find.text(LessonRejection.missingKey.message), findsOneWidget);
      expect(tutor.calls, isEmpty);
      expect((await server.auth.homeVisit('sam'))!.pending, isNull);
      expect(tutor.opens.map((call) => call.$1).toSet(), {'openai'});
      expect(find.text('Manage connections'), findsOneWidget);
      expect(find.text('Start without a plan'), findsNothing);
    },
  );

  testWidgets('a message nobody can pay for waits for another connection', (
    t,
  ) async {
    await openTutor(t);
    tutor.refusal = LessonRejection.weekly;
    await t.enterText(find.byType(TextField), 'Not yet');
    await t.pump();
    await tap(t, 'Send');
    expect(find.text(LessonRejection.weekly.message), findsOneWidget);
    expect(find.text('Reconnect'), findsNothing);
    expect(find.text('Start without a plan'), findsNothing);
    await tap(t, 'Manage connections');
    expect(find.text('Connections'), findsOneWidget);
    await tap(t, 'Back to tutor');
    expect(find.text('Not yet'), findsOneWidget);
    tutor.refusal = null;
    await tap(t, 'Send');
    expect(find.text('Manage connections'), findsNothing);
    expect(find.text('Try this.'), findsOneWidget);
    expect(tutor.sends, ['Not yet', 'Not yet']);
    expect(tutor.opens, hasLength(1));
  });

  testWidgets('a computer left alone for an hour comes back to a new visit', (
    t,
  ) async {
    await openTutor(t);
    final change = t.binding.handleAppLifecycleStateChanged;
    Future<void> elsewhere(Duration time) async {
      change(AppLifecycleState.inactive);
      await t.pump();
      now = now.add(time);
      change(AppLifecycleState.resumed);
      await t.pumpThroughConnection();
    }

    await elsewhere(const Duration(minutes: 59));
    expect(tutor.opens, hasLength(1));
    // The first absence is over, so the two do not add up.
    await elsewhere(const Duration(minutes: 59));
    expect(tutor.opens, hasLength(1));
    await elsewhere(const Duration(hours: 9));
    expect(tutor.opens, hasLength(2));
    expect(tutor.opens.last.$2, isNot(tutor.opens.first.$2));
  });

  testWidgets('a key the provider refuses can be replaced in the lesson', (
    t,
  ) async {
    await openTutor(t);
    tutor.home.addError(ReplyFailure.credit);
    await t.pumpThroughConnection();
    expect(
      find.text('Your OpenAI account has no credit left.'),
      findsOneWidget,
    );
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('Manage connections'), findsOneWidget);
    tutor.home.add([greeting]);
    await t.pumpThroughConnection();
    expect(find.text('Manage connections'), findsNothing);
    tutor.next(plan);
    await t.pumpThroughConnection();
    await tap(t, 'Start');
    tutor.feed.addError(ReplyFailure.outage);
    await t.pumpThroughConnection();
    expect(find.textContaining('temporarily unavailable'), findsOneWidget);
    expect(find.text('Manage connections'), findsNothing);
    tutor.feed.addError(ReplyFailure.key);
    await t.pumpThroughConnection();
    expect(find.text('OpenAI didn’t accept your API key.'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'Half an answer');
    server.keys.add({'provider': 'google', 'hint': '1234'});
    await tap(t, 'Manage connections');
    expect(find.text('Connections'), findsOneWidget);
    expect(find.text('Use in a new chat'), findsNothing);
    await tap(t, 'Back to tutor');
    expect(find.text('Half an answer'), findsOneWidget);
    expect(tutor.calls.where((call) => call.startsWith('watch')), hasLength(1));
  });

  testWidgets('leaving a lesson while offline still ends at Home', (t) async {
    await openTutor(t);
    tutor.next(plan);
    await t.pumpThroughConnection();
    await tap(t, 'Start');
    expect(find.byTooltip('Leave lesson'), findsOneWidget);
    server.offline = tutor.lost = true;
    await t.tap(find.byTooltip('Leave lesson'));
    await t.pumpThroughConnection();
    expect(find.text('Write a message…'), findsOneWidget);
    expect(find.text('Connections'), findsNothing);
    server.offline = tutor.lost = false;
    await t.pump(const Duration(seconds: 5));
    await t.pumpThroughConnection();
    expect(find.textContaining('Trying again'), findsNothing);
    expect(find.textContaining('Reconnecting'), findsNothing);
  });

  testWidgets('stale proposal needs another confirmation', (t) async {
    await openTutor(t);
    tutor.failure = HomeFailure.changed;
    tutor.next(plan);
    await t.pumpThroughConnection();
    await tap(t, 'Start');
    expect(tutor.watches, 2);
    expect(find.textContaining('plan changed'), findsOneWidget);
    expect(find.text('Start'), findsNothing);
    expect((await server.auth.homeVisit('sam'))!.pending, isNull);
  });

  testWidgets(
    'History survives a short switch but an hour away opens a visible fresh home',
    (t) async {
      server.pages.add(([first], false, 'more'));
      await openTutor(t);
      await tap(t, 'History');
      await hide(t);
      now = now.add(const Duration(minutes: 59));
      await resume(t);
      expect(find.text('Dot plots'), findsOneWidget);
      expect(find.text('Show older lessons'), findsOneWidget);
      expect(tutor.opens, hasLength(1));
      expect(server.cursors, [null]);

      await hide(t);
      now = now.add(const Duration(hours: 1));
      await resume(t);
      expect(find.text('Recent lessons'), findsNothing);
      expect(find.text(greeting.text), findsOneWidget);
      expect(tutor.opens, hasLength(2));
      expect(tutor.opens.last, isNot(tutor.opens.first));
      expect(server.cursors, [null]);
    },
  );

  testWidgets(
    'foreground time is ignored, short background preserves draft, exact hour resets',
    (t) async {
      await openTutor(t);
      await t.enterText(find.byType(TextField), 'unfinished');
      now = now.add(const Duration(days: 1));
      await hide(t);
      now = now.add(const Duration(minutes: 59));
      await resume(t);
      expect(find.text('unfinished'), findsOneWidget);
      expect(tutor.opens, hasLength(1));
      expect(tutor.watches, 2);
      await hide(t);
      now = now.add(const Duration(hours: 1));
      await resume(t);
      expect(tutor.opens, hasLength(2));
      expect(tutor.opens.last, isNot(tutor.opens.first));
      expect(find.text('unfinished'), findsNothing);
    },
  );

  testWidgets('a message on its way is locked, and its reply can be stopped', (
    t,
  ) async {
    await openTutor(t);
    await t.enterText(find.byType(TextField), 'One');
    await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await t.pump();
    expect(tutor.sends, isEmpty);
    expect(
      t.widget<TextField>(find.byType(TextField)).controller!.text,
      'One\n',
    );
    final arriving = tutor.sending = Completer();
    await t.enterText(find.byType(TextField), 'Two');
    await t.pump();
    final line = t.getRect(find.byType(TextField));
    await t.tap(find.text('Send'));
    await t.pump();
    expect(t.getRect(find.byType(TextField)).width, line.width);
    expect(find.text('Sending…'), findsOneWidget);
    expect(find.byTooltip('Stop'), findsNothing);
    expect(t.widget<TextField>(find.byType(TextField)).readOnly, isTrue);
    final asked = [
      greeting,
      (
        speaker: Speaker.learner,
        text: 'Two',
        order: 1,
        step: 0,
        activity: null,
        question: null,
        picture: null,
        material: null,
        streaming: false,
      ),
    ];
    tutor.home.add(asked);
    await t.pump();
    await t.pump();
    arriving.completeError(AuthFailure.unavailable);
    await t.pump();
    expect(t.getRect(find.byType(TextField)).width, line.width);
    await t.tap(find.byTooltip('Stop'));
    await t.pump();
    expect(tutor.stops, 1);
    expect(find.bySemanticsLabel('Stopping…'), findsOneWidget);
    await t.tap(find.byTooltip('Stop'), warnIfMissed: false);
    expect(tutor.stops, 1);
    tutor.home
      ..add(asked)
      ..addError(ReplyFailure.stopped);
    await t.pump();
    await t.pump();
    expect(find.text('You stopped this reply.'), findsOneWidget);
    expect(find.byTooltip('Stop'), findsNothing);
    tutor.sending = null;
    await t.enterText(find.byType(TextField), 'Three');
    await t.pump();
    await tap(t, 'Send');
    expect(tutor.sends, ['Two', 'Three']);
  });

  testWidgets('a message that arrives late clears its draft', (t) async {
    await openTutor(t);
    final arriving = tutor.sending = Completer();
    await t.enterText(find.byType(TextField), 'Two');
    await t.pump();
    await t.tap(find.text('Send'));
    await t.pump();
    arriving.completeError(AuthFailure.unavailable);
    await t.pumpThroughConnection();
    expect(find.textContaining('may still arrive'), findsOneWidget);
    expect(find.text('Two'), findsOneWidget);
    tutor.home.add([
      greeting,
      (
        speaker: Speaker.learner,
        text: 'Two',
        order: 1,
        step: 0,
        activity: null,
        question: null,
        picture: null,
        material: null,
        streaming: false,
      ),
      (
        speaker: Speaker.tutor,
        text: 'Try this.',
        order: 1,
        step: 1,
        activity: null,
        question: null,
        picture: null,
        material: null,
        streaming: false,
      ),
    ]);
    await t.pumpThroughConnection();
    expect(find.textContaining('may still arrive'), findsNothing);
    expect(
      t.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
    expect(tutor.sends, ['Two']);
  });

  testWidgets('a message that arrives during a lesson clears its draft', (
    t,
  ) async {
    tutor.last = (
      threadId: 'original',
      provider: 'openai',
      lastActivityAt: now,
      preview: 'Router entries',
      finished: false,
    );
    await openTutor(t);
    final arriving = tutor.sending = Completer();
    await t.enterText(find.byType(TextField), 'Two');
    await t.pump();
    await t.tap(find.text('Send'));
    await t.pump();
    arriving.completeError(AuthFailure.unavailable);
    await t.pumpThroughConnection();
    await tap(t, 'Resume lesson');
    await t.tap(find.byTooltip('Leave lesson'));
    await t.pumpThroughConnection();
    expect(find.text('Two'), findsOneWidget);
    tutor.home.add([
      greeting,
      (
        speaker: Speaker.learner,
        text: 'Two',
        order: 1,
        step: 0,
        activity: null,
        question: null,
        picture: null,
        material: null,
        streaming: false,
      ),
      (
        speaker: Speaker.tutor,
        text: 'Try this.',
        order: 1,
        step: 1,
        activity: null,
        question: null,
        picture: null,
        material: null,
        streaming: false,
      ),
    ]);
    await t.pumpThroughConnection();
    expect(
      t.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
  });

  testWidgets('a retry that gets no response reconnects by itself', (t) async {
    await openTutor(t);
    tutor.home
      ..add([
        greeting,
        (
          speaker: Speaker.learner,
          text: 'Two',
          order: 1,
          step: 0,
          activity: null,
          question: null,
          picture: null,
          material: null,
          streaming: false,
        ),
      ])
      ..addError(ReplyFailure.refused);
    await t.pumpThroughConnection();
    tutor.retryError = AuthFailure.unavailable;
    final watches = tutor.watches;
    await tap(t, 'Try again');
    expect(tutor.retries, ['home']);
    expect(tutor.watches, watches + 1);
  });

  testWidgets('a visit that began while Home was open keeps its draft', (
    t,
  ) async {
    tutor.last = (
      threadId: 'original',
      provider: 'openai',
      lastActivityAt: now,
      preview: 'Router entries',
      finished: false,
    );
    await openTutor(t);
    await hide(t);
    now = now.add(const Duration(hours: 1));
    await resume(t);
    expect(tutor.opens, hasLength(2));
    await t.enterText(find.byType(TextField), 'Keep this draft');
    await tap(t, 'Resume lesson');
    await t.tap(find.byTooltip('Leave lesson'));
    await t.pumpThroughConnection();
    expect(find.text('Keep this draft'), findsOneWidget);
  });

  testWidgets('a session that ends while connections load still signs out', (
    t,
  ) async {
    await openTutor(t);
    final loading = server.loading = Completer();
    await t.openConnections();
    tutor.home.addError(AuthFailure.expired);
    await t.pump();
    await t.pump();
    loading.complete();
    await t.pumpThroughConnection();
    expect(find.text('Send code'), findsOneWidget);
  });

  testWidgets('an update that comes after Home gave up on it still counts', (
    t,
  ) async {
    await openTutor(t);
    tutor.home.add([greeting]);
    await t.pump();
    await t.pump();
    await t.enterText(find.byType(TextField), 'Two');
    await t.pump();
    final arriving = tutor.sending = Completer();
    await t.tap(find.text('Send'));
    await t.pump(const Duration(seconds: 61));
    expect(find.textContaining('Reconnecting'), findsOneWidget);
    tutor.sending = null;
    arriving.complete();
    await t.pump();
    await t.pump();
    expect(find.textContaining('Reconnecting'), findsNothing);
    await t.enterText(find.byType(TextField), 'Three');
    await t.pump();
    await tap(t, 'Send');
    expect(tutor.sends, ['Two', 'Three']);
  });

  testWidgets('Home comes back by itself once the tutor can be reached', (
    t,
  ) async {
    tutor.lost = true;
    await openTutor(t);
    expect(find.textContaining('Trying again'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'Half a reply');
    tutor.lost = false;
    await t.pump(const Duration(seconds: 4));
    await t.pumpThroughConnection();
    expect(find.textContaining('Trying again'), findsNothing);
    expect(find.text('Reconnect'), findsNothing);
    expect(find.text('Half a reply'), findsOneWidget);
    expect(tutor.opens.toSet(), hasLength(1));
    tutor.home.addError(AuthFailure.unavailable);
    await t.pump();
    expect(find.textContaining('Reconnecting'), findsOneWidget);
    // It asks for nothing, so only a small way to hurry is offered.
    expect(find.widgetWithText(TextButton, 'Reconnect'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Reconnect'), findsNothing);
    expect(find.text('Start without a plan'), findsNothing);
    final watches = tutor.watches;
    await t.pump(const Duration(seconds: 2));
    await t.pumpThroughConnection();
    expect(tutor.watches, watches + 1);
    expect(find.textContaining('Reconnecting'), findsNothing);
    await tap(t, 'Send');
    expect(tutor.sends, ['Half a reply']);
  });

  testWidgets(
    'open retry and restart use the persisted visit key until an hour away',
    (t) async {
      tutor.lost = true;
      await openTutor(t);
      tutor.lost = false;
      final tries = tutor.opens.length;
      await tap(t, 'Reconnect');
      await hide(t);
      now = now.add(const Duration(minutes: 59));
      await t.pumpWidget(const SizedBox());
      await resume(t);
      await restart(t);
      expect(tutor.opens, hasLength(tries + 2));
      expect(tutor.opens.toSet(), hasLength(1));
      await hide(t);
      now = now.add(const Duration(hours: 1));
      await t.pumpWidget(const SizedBox());
      await resume(t);
      await restart(t);
      expect(tutor.opens.last, isNot(tutor.opens.first));
      await t.openConnections();
      await tap(t, 'Sign out');
      expect(await server.auth.storage.readAll(), isEmpty);
    },
  );

  testWidgets(
    'the only available key starts a fresh visit after a payer or account change',
    (t) async {
      await openTutor(t);
      server.keys = [
        {'provider': 'google', 'hint': '1234'},
      ];
      await restart(t);
      expect(find.byType(TutorChoice), findsNothing);
      expect(tutor.opens.last.$1, 'google');
      server.id = 'someone else';
      server.keys = [
        {'provider': 'openai', 'hint': '1234'},
      ];
      await restart(t);
      expect(tutor.opens.map((call) => call.$1), [
        'openai',
        'google',
        'openai',
      ]);
      expect(tutor.opens.map((call) => call.$2).toSet(), hasLength(3));
      expect((await server.auth.homeVisit(server.id))?.provider, 'openai');
    },
  );

  testWidgets(
    'multiple keys retain a usable preference and ask if it disappears',
    (t) async {
      await openTutor(t);
      server.keys.add({'provider': 'google', 'hint': '1234'});
      await restart(t);
      expect(tutor.opens.last, tutor.opens.first);
      server.keys.first = {'provider': 'anthropic', 'hint': '4321'};
      await restart(t);
      expect(find.byType(TutorChoice), findsOneWidget);
      expect(tutor.opens, hasLength(2));
    },
  );
}
