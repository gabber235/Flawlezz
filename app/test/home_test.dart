import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learner/auth.dart';
import 'package:learner/lessons.dart';
import 'package:learner/main.dart';
import 'package:learner_ui/home.dart';
import 'package:material_ui/material_ui.dart';

import 'connection_test.dart' show Server, LessonFixture, session;

const greeting = (
  speaker: Speaker.tutor,
  text: 'What are you studying?',
  order: 0,
  step: 1,
  activity: null,
  question: null,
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

  final opens = <(String, String)>[];
  final starts = <(String, String)>[];
  final sends = <String>[];
  final retries = <String>[];
  @override
  Future<void> retryReply(String threadId, {required bool home}) async {
    expect(home, isTrue);
    retries.add(threadId);
  }

  late ValueChanged<Proposal?> next;
  late StreamController<List<Turn>> home;
  Exception? failure;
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
  Future<void> sendHome(String threadId, String text) async {
    sends.add(text);
    home.add([
      greeting,
      (
        speaker: Speaker.learner,
        text: text,
        order: sends.length,
        step: 0,
        activity: null,
        question: null,
        streaming: false,
      ),
      (
        speaker: Speaker.tutor,
        text: 'Try this.',
        order: sends.length,
        step: 1,
        activity: null,
        question: null,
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
    final button = find.text(label);
    await t.ensureVisible(button);
    await t.tap(button);
    await t.pumpAndSettle();
  }

  Future<void> restart(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(
      Learner(auth: server.auth, lessons: tutor, now: () => now),
    );
    await t.pumpAndSettle();
  }

  Future<void> choose(WidgetTester t) async {
    await restart(t);
    expect(tutor.opens, isEmpty);
    await tap(t, 'My OpenAI key');
  }

  Future<void> hide(WidgetTester t) async {
    final change = t.binding.handleAppLifecycleStateChanged;
    change(AppLifecycleState.inactive);
    change(AppLifecycleState.hidden);
    change(AppLifecycleState.paused);
    await t.pumpAndSettle();
  }

  Future<void> resume(WidgetTester t) async {
    final change = t.binding.handleAppLifecycleStateChanged;
    change(AppLifecycleState.hidden);
    change(AppLifecycleState.inactive);
    change(AppLifecycleState.resumed);
    await t.pumpAndSettle();
  }

  final first = {
    'threadId': 'original',
    'preview': 'Dot plots',
    'provider': 'trial',
    'lastActivityAt': 1767225600000.0,
  };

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
        await choose(t);
        expect(server.cursors, isEmpty);
        await tap(t, 'History');
        expect(find.text(greeting.text), findsNothing);
        expect(find.text('Hosted trial'), findsOneWidget);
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
        expect(find.text('Hosted trial'), findsOneWidget);
        expect(await server.auth.activeLesson('sam'), (
          provider: 'trial',
          threadId: 'original',
          tutorFirst: true,
        ));
        await restart(t);
        expect(tutor.calls, ['watch original', 'watch original']);
        await t.tap(find.byTooltip('Leave lesson'));
        await t.pumpAndSettle();
        expect(tutor.opens, [tutor.opens.first, tutor.opens.first]);
        expect(find.text(greeting.text), findsOneWidget);
        expect(await server.auth.activeLesson('sam'), isNull);
      },
    );
  }

  testWidgets(
    'missing list endpoint recovers in place and preserves the home draft',
    (t) async {
      await choose(t);
      await t.enterText(find.byType(TextField), 'unfinished');
      await tap(t, 'History');
      expect(find.text('Recent lessons are unavailable.'), findsOneWidget);
      server.pages.add(([], true, 'end'));
      await tap(t, 'Try again');
      expect(find.textContaining('Start a lesson from Home'), findsOneWidget);
      await tap(t, 'Home');
      expect(find.text('unfinished'), findsOneWidget);
      expect(tutor.opens, hasLength(1));
    },
  );

  testWidgets('failed continuation keeps rows and retries the same cursor', (
    t,
  ) async {
    server.pages.add(([first], false, 'more'));
    await choose(t);
    await tap(t, 'History');
    await tap(t, 'Show older lessons');
    expect(find.text('Dot plots'), findsOneWidget);
    server.pages.add(([], true, 'end'));
    await tap(t, 'Try again');
    expect(server.cursors, [null, 'more', 'more']);
    expect(find.text('Dot plots'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text(greeting.text), findsOneWidget);
  });

  testWidgets('expiry during pagination removes all history and visit data', (
    t,
  ) async {
    server.pages.add(([first], false, 'more'));
    await choose(t);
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
    await choose(t);
    await tap(t, 'History');
    await tap(t, 'Dot plots');
    server.id = 'alex';
    await restart(t);
    expect(tutor.calls, ['watch original']);
    expect(find.text('My OpenAI key'), findsOneWidget);
    expect(await server.auth.activeLesson('alex'), isNull);
  });

  testWidgets(
    'a repeated cursor stops and can recover without duplicating rows',
    (t) async {
      server.pages.addAll([
        ([first], false, 'a'),
        ([], false, 'a'),
        ([first], true, 'end'),
      ]);
      await choose(t);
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
      await choose(t);
      await tap(t, 'History');
      await tap(t, 'Dot plots');
      tutor.feed.addError(LessonFailure.inaccessible);
      await t.pumpAndSettle();
      expect(tutor.calls, ['watch original']);
      expect(await server.auth.activeLesson('sam'), isNull);
      expect(tutor.opens.toSet(), hasLength(1));
      expect(find.text(greeting.text), findsOneWidget);
    },
  );

  testWidgets(
    'tutor opens, learner revises, Start only watches the committed lesson',
    (t) async {
      await choose(t);
      expect(find.text(greeting.text), findsOneWidget);
      await t.enterText(find.byType(TextField), 'Stats');
      await t.pump();
      await tap(t, 'Send');
      tutor.next(plan);
      await t.pumpAndSettle();
      expect(find.text('15 min'), findsOneWidget);
      final alternative = find.textContaining('Plots', findRichText: true).last;
      await t.ensureVisible(alternative);
      await t.tap(alternative);
      await t.pumpAndSettle();
      expect(tutor.sends, ['Stats', 'Let’s try Plots instead.']);
      expect(tutor.starts, isEmpty);
      tutor.next((
        id: 'v2',
        pick: plan.alternatives.first,
        scope: null,
        minutes: null,
        alternatives: [],
      ));
      await t.pumpAndSettle();
      await t.tap(find.text('Start'));
      await t.tap(find.text('Start'));
      await t.pumpAndSettle();
      expect(tutor.starts, [('home', 'v2')]);
      expect(tutor.calls, ['watch lesson']);
      expect(find.byType(LessonEntrance), findsOneWidget);
      expect(find.text('Your request'), findsNothing);
      tutor.feed.add([greeting]);
      await t.pumpAndSettle();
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
    await choose(t);
    tutor.home.add([]);
    tutor.home.addError(ReplyFailure.refused);
    await t.pumpAndSettle();
    expect(tutor.retries, isEmpty);
    await tap(t, 'Retry reply');
    expect(tutor.retries, ['home']);
    expect(tutor.sends, isEmpty);
    expect(tutor.opens, hasLength(1));
    expect(find.text(greeting.text), findsOneWidget);
  });

  testWidgets('shortening a lesson asks first and preserves an unsent draft', (
    t,
  ) async {
    await choose(t);
    tutor.next(plan);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'My own plan');
    await t.pump();
    await tap(t, 'Only 5 minutes?');
    expect(tutor.sends, isEmpty);
    expect(find.text('My own plan'), findsOneWidget);
    await t.enterText(find.byType(TextField), '');
    await t.pump();
    await tap(t, 'Only 5 minutes?');
    expect(tutor.sends, ['I only have 5 minutes. Can we shorten this?']);
    expect(tutor.starts, isEmpty);
    tutor.next((
      id: 'short',
      pick: plan.pick,
      minutes: 5,
      scope: null,
      alternatives: [],
    ));
    await t.pumpAndSettle();
    expect(find.text('Only 5 minutes?'), findsNothing);
    await tap(t, 'Start');
    expect(tutor.starts, [('home', 'short')]);
  });

  testWidgets(
    'restart retries only the original pending pair after an ambiguous Start',
    (t) async {
      await choose(t);
      tutor.failure = AuthFailure.unavailable;
      tutor.next(plan);
      await t.pumpAndSettle();
      await tap(t, 'Start');
      await restart(t);
      expect(tutor.opens, hasLength(1));
      tutor.failure = null;
      await tap(t, 'Retry Start');
      expect(tutor.starts, [('home', 'v1'), ('home', 'v1')]);
      expect(tutor.calls, ['watch lesson']);
    },
  );

  testWidgets(
    'leaving a started lesson reuses the visit and retires its Start',
    (t) async {
      await choose(t);
      tutor.next(plan);
      await t.pumpAndSettle();
      await tap(t, 'Start');
      await t.tap(find.byTooltip('Leave lesson'));
      await t.pumpAndSettle();
      tutor.next(plan);
      await t.pumpAndSettle();
      expect(tutor.opens.toSet(), hasLength(1));
      expect(find.text('Start'), findsNothing);
      expect(await server.auth.activeLesson('sam'), isNull);
      expect((await server.auth.homeVisit('sam'))!.pending, isNull);
    },
  );

  testWidgets('reduced motion presents the lesson immediately', (t) async {
    await t.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: LessonEntrance(child: SizedBox()),
      ),
    );
    expect(find.byType(Opacity), findsNothing);
    expect(find.byType(Transform), findsNothing);
  });

  testWidgets(
    'unversioned plans keep chat and direct entry available without Start',
    (t) async {
      await choose(t);
      tutor.next((
        id: null,
        pick: plan.pick,
        scope: null,
        minutes: 15,
        alternatives: plan.alternatives,
      ));
      await t.pumpAndSettle();
      expect(find.text('Averages'), findsOneWidget);
      expect(find.text('Start'), findsNothing);
      await tap(t, 'Enter a lesson directly');
      expect(find.text('Your request'), findsOneWidget);
      expect(tutor.starts, isEmpty);
      expect(tutor.calls, isEmpty);
    },
  );

  testWidgets(
    'home expiry clears the visit and stops watching before sign-in',
    (t) async {
      await choose(t);
      tutor.home.addError(AuthFailure.expired);
      await t.pumpAndSettle();
      expect(find.text('Send code'), findsOneWidget);
      expect(tutor.home.hasListener, isFalse);
      expect(await server.auth.storage.readAll(), isEmpty);
    },
  );

  testWidgets(
    'a rejected Start keeps its payer and never starts a manual lesson',
    (t) async {
      await choose(t);
      tutor.failure = LessonRejection.missingKey;
      tutor.next(plan);
      await t.pumpAndSettle();
      await tap(t, 'Start');
      expect(find.text(LessonRejection.missingKey.message), findsOneWidget);
      expect(tutor.calls, isEmpty);
      expect((await server.auth.homeVisit('sam'))!.pending, isNull);
      expect(tutor.opens.single.$1, 'openai');
    },
  );

  testWidgets('stale proposal needs another confirmation', (t) async {
    await choose(t);
    tutor.failure = HomeFailure.changed;
    tutor.next(plan);
    await t.pumpAndSettle();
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
      await choose(t);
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
      await choose(t);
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

  testWidgets(
    'open retry and restart use the persisted visit key until an hour away',
    (t) async {
      tutor.lost = true;
      await choose(t);
      tutor.lost = false;
      await tap(t, 'Reconnect');
      await hide(t);
      now = now.add(const Duration(minutes: 59));
      await t.pumpWidget(const SizedBox());
      await resume(t);
      await restart(t);
      expect(tutor.opens, hasLength(3));
      expect(tutor.opens.toSet(), hasLength(1));
      await hide(t);
      now = now.add(const Duration(hours: 1));
      await t.pumpWidget(const SizedBox());
      await resume(t);
      await restart(t);
      expect(tutor.opens.last, isNot(tutor.opens.first));
      await tap(t, 'Connections');
      await tap(t, 'Sign out');
      expect(await server.auth.storage.readAll(), isEmpty);
    },
  );

  testWidgets('missing payer and another learner never inherit a connection', (
    t,
  ) async {
    await choose(t);
    server.keys = [
      {'provider': 'google', 'hint': '1234'},
    ];
    await restart(t);
    expect(find.text('Model connected'), findsOneWidget);
    server.id = 'someone else';
    server.keys = [
      {'provider': 'openai', 'hint': '1234'},
    ];
    await restart(t);
    expect(tutor.opens, hasLength(1));
    expect(await server.auth.storage.readAll(), session);
  });
}
