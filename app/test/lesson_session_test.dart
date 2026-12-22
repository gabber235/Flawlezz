import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:learner/auth.dart';
import 'package:learner/lesson_session.dart';
import 'package:learner/lessons.dart';
import 'package:learner_ui/sign_in.dart';
import 'package:material_ui/material_ui.dart';
import 'package:visual_kit/test_fonts.dart';
import 'package:visual_kit/visual_kit.dart' show StagePalette, StageTheme;

class _Lessons extends Fake implements Lessons {
  final starts = <String>[];
  final sends = <String>[];
  final watches = <String>[];
  final retries = <String>[];
  @override
  Future<void> retryReply(String threadId, {required bool home}) async {
    expect(home, isFalse);
    retries.add(threadId);
    if (rejection case final reason?) throw reason;
  }

  late StreamController<List<Turn>> controller;
  LessonRejection? rejection;
  bool loseResponse = false;
  Completer<void>? cancel;
  Completer<String>? starting;

  @override
  Future<String> start(String provider) async {
    starts.add(provider);
    return starting?.future ?? 'thread';
  }

  @override
  Future<void> send(String threadId, String text) async {
    expect(threadId, 'thread');
    sends.add(text);
    if (rejection case final reason?) throw reason;
    if (loseResponse) throw AuthFailure.unavailable;
  }

  @override
  Stream<List<Turn>> watch(String threadId) {
    watches.add(threadId);
    controller = StreamController(
      onCancel: () async {
        await cancel?.future;
      },
    );
    return controller.stream;
  }
}

Turn request(int order, String text) => (
  order: order,
  step: 0,
  text: text,
  activity: null,
  question: null,
  streaming: false,
  speaker: Speaker.learner,
);
Turn reply(int order, String text, {bool live = false, int step = 1}) => (
  order: order,
  step: step,
  text: text,
  activity: null,
  question: null,
  streaming: live,
  speaker: Speaker.tutor,
);

void main() {
  setUpAll(() => loadStageFonts('../packages/visual_kit/fonts'));
  late _Lessons lessons;
  bool? left;
  String? carried;
  Future<void> open(
    WidgetTester t, {
    bool resume = false,
    bool wide = false,
    Future<void> Function(String)? onStarted,
  }) async {
    lessons = _Lessons();
    left = null;
    carried = null;
    t.view
      ..physicalSize = wide ? const Size(1200, 750) : const Size(320, 568)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      StageTheme(
        palette: StagePalette.day,
        child: MaterialApp(
          theme: learnerTheme(StagePalette.day),
          home: LessonSession(
            lessons: lessons,
            provider: 'trial',
            threadId: resume ? 'thread' : null,
            openingTopic: resume ? null : 'Shadows',
            onStarted: onStarted ?? (_) async {},
            onLeave: ({required expired, rejectedDraft}) {
              left = expired;
              carried = rejectedDraft;
            },
          ),
        ),
      ),
    );
    await t.pump();
  }

  Future<void> tap(WidgetTester t, Finder finder) async {
    await t.tap(finder);
    await t.pumpAndSettle();
  }

  for (final wide in [false, true]) {
    testWidgets('one exchange, interrupted stream and notebook (wide=$wide)', (
      t,
    ) async {
      await open(t, wide: wide);
      expect(lessons.starts, isEmpty);
      expect(lessons.watches, isEmpty);
      expect(find.text('Shadows'), findsOneWidget);
      await tap(t, find.byTooltip('Send request'));
      expect(lessons.starts, ['trial']);
      final first = request(0, 'Shadows');
      lessons.controller.add([first, reply(0, 'Part', live: true)]);
      await t.pumpAndSettle();
      expect(find.text('Part'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      final old = lessons.controller;
      old.addError(AuthFailure.unavailable);
      await t.pumpAndSettle();
      expect(find.text('Part'), findsOneWidget);
      await tap(t, find.text('Reconnect'));
      expect(old.hasListener, isFalse);
      expect(lessons.retries, isEmpty);
      expect(lessons.watches, ['thread', 'thread']);
      expect(lessons.sends, ['Shadows']);
      final saved = [
        first,
        reply(0, 'Part one'),
        reply(0, 'Part two', step: 2),
      ];
      lessons.controller.add(saved);
      await t.pumpAndSettle();
      expect(find.text('Part one\n\nPart two'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'Next');
      await t.pump();
      await tap(t, find.byTooltip('Send answer'));
      expect(lessons.sends, ['Shadows', 'Next']);
      lessons.controller.add([
        ...saved,
        request(1, 'Next'),
        reply(1, 'Second'),
      ]);
      await t.pumpAndSettle();
      expect(find.text('Shadows'), findsNothing);
      await t.enterText(find.byType(TextField), 'My draft');
      await tap(t, find.text('Notebook'));
      await tap(t, find.text('Turn 1'));
      expect(find.byType(TextField), findsNothing);
      await tap(t, find.text('Back to latest'));
      expect(find.text('My draft'), findsOneWidget);
      if (!wide) {
        t.view.viewInsets = const FakeViewPadding(bottom: 310);
        await t.pumpAndSettle();
        expect(find.byTooltip('Send answer').hitTestable(), findsOneWidget);
      }
      await t.tap(find.byTooltip('Leave lesson'));
      await t.pump();
      expect(left, false);
      expect(lessons.controller.hasListener, isFalse);
    });
  }

  for (final saved in [true, false]) {
    testWidgets(
      'lost response checks a new snapshot before recovering draft (saved=$saved)',
      (t) async {
        await open(t, resume: true);
        expect(lessons.starts, isEmpty);
        final previous = [request(0, 'Same'), reply(0, 'Again?')];
        lessons.controller.add(previous);
        await t.pumpAndSettle();
        lessons.loseResponse = true;
        await t.enterText(find.byType(TextField), 'Same');
        await t.pump();
        await tap(t, find.byTooltip('Send answer'));
        expect(lessons.watches, ['thread', 'thread']);
        expect(find.byType(TextField), findsNothing);
        lessons.controller.add([
          ...previous,
          if (saved) ...[request(1, 'Same'), reply(1, 'Done')],
        ]);
        await t.pumpAndSettle();
        expect(
          t.widget<TextField>(find.byType(TextField)).controller!.text,
          saved ? '' : 'Same',
        );
        if (!saved) {
          lessons.controller.add([
            ...previous,
            request(1, 'Same'),
            reply(1, 'Done'),
          ]);
          await t.pumpAndSettle();
          expect(
            t.widget<TextField>(find.byType(TextField)).controller!.text,
            isEmpty,
          );
        }
        expect(lessons.sends, ['Same']);
      },
    );
  }

  for (final reason in [LessonRejection.ended, LessonRejection.exhausted]) {
    testWidgets(
      'mid-lesson rejection keeps the answer and stops watching ($reason)',
      (t) async {
        await open(t, resume: true);
        lessons.controller.add([request(0, 'First'), reply(0, 'Next?')]);
        await t.pumpAndSettle();
        lessons.rejection = reason;
        await t.enterText(find.byType(TextField), 'My answer');
        await t.pump();
        await tap(t, find.byTooltip('Send answer'));
        expect(find.text(reason.message), findsOneWidget);
        expect(find.text('My answer'), findsOneWidget);
        expect(find.byTooltip('Send answer'), findsNothing);
        expect(find.text('Reconnect'), findsNothing);
        expect(lessons.controller.hasListener, isFalse);
        await t.ensureVisible(find.text('Choose a connection'));
        await t.tap(find.text('Choose a connection'));
        await t.pump();
        expect(left, false);
        expect(carried, 'My answer');
        expect(lessons.starts, isEmpty);
        expect(lessons.watches, ['thread']);
        expect(lessons.sends, ['My answer']);
      },
    );
  }

  testWidgets(
    'locked storage holds the first send and retries the same reference',
    (t) async {
      var attempts = 0;
      await open(
        t,
        onStarted: (thread) async {
          expect(thread, 'thread');
          if (++attempts == 1) throw AuthFailure.storage;
        },
      );
      await tap(t, find.byTooltip('Send request'));
      expect(find.text(AuthFailure.storage.message), findsOneWidget);
      expect(lessons.sends, isEmpty);
      await tap(t, find.byTooltip('Send request'));
      expect(attempts, 2);
      expect(lessons.starts, ['trial']);
      expect(lessons.sends, ['Shadows']);
      lessons.controller.add([request(0, 'Shadows'), reply(0, 'Ready')]);
      await t.pumpAndSettle();
    },
  );

  testWidgets('system back closes the notebook before leaving a lesson', (
    t,
  ) async {
    await open(t, resume: true);
    lessons.controller.add([request(0, 'Question'), reply(0, 'Answer')]);
    await t.pumpAndSettle();
    await tap(t, find.text('Notebook'));
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(left, isNull);
    expect(find.text('Answer'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pump();
    expect(left, isFalse);
  });

  testWidgets('a stalled reply can reconnect without sending again', (t) async {
    await open(t);
    await tap(t, find.byTooltip('Send request'));
    lessons.controller.add([request(0, 'Shadows')]);
    await t.pump();
    await t.pump(const Duration(seconds: 61));
    expect(lessons.retries, isEmpty);
    await tap(t, find.text('Reconnect'));
    expect(lessons.retries, ['thread']);
    lessons.controller.add([request(0, 'Shadows'), reply(0, 'Ready')]);
    await t.pumpAndSettle();
    expect(find.text('Ready'), findsOneWidget);
    expect(lessons.sends, ['Shadows']);
  });

  testWidgets(
    'a failed reply is recoverable immediately and a spent trial never resends',
    (t) async {
      await open(t, resume: true);
      lessons.controller.add([request(0, 'Already sent')]);
      lessons.controller.addError(ReplyFailure.refused);
      await t.pumpAndSettle();
      expect(lessons.retries, isEmpty);
      lessons.rejection = LessonRejection.exhausted;
      await tap(t, find.text('Reconnect'));
      expect(lessons.retries, ['thread']);
      expect(lessons.sends, isEmpty);
      expect(find.text(LessonRejection.exhausted.message), findsOneWidget);
      await t.tap(find.byTooltip('Leave lesson'));
      await t.pump();
      expect(left, isFalse);
      expect(carried, isNull);
    },
  );

  testWidgets(
    'hours in background preserve the draft and refresh only the feed',
    (t) async {
      await open(t, resume: true);
      lessons.controller.add([request(0, 'Shadows'), reply(0, 'Ready')]);
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'Still thinking');
      final change = t.binding.handleAppLifecycleStateChanged;
      change(AppLifecycleState.inactive);
      change(AppLifecycleState.hidden);
      change(AppLifecycleState.paused);
      await t.pump(const Duration(hours: 8));
      change(AppLifecycleState.hidden);
      change(AppLifecycleState.inactive);
      change(AppLifecycleState.resumed);
      await t.pump();
      lessons.controller.add([request(0, 'Shadows'), reply(0, 'Ready')]);
      await t.pumpAndSettle();
      expect(find.text('Still thinking'), findsOneWidget);
      expect(lessons.watches, ['thread', 'thread']);
      expect(lessons.starts, isEmpty);
      expect(lessons.sends, isEmpty);
    },
  );

  testWidgets('expiry drains the socket before account handoff', (t) async {
    await open(t, resume: true);
    lessons.cancel = Completer();
    lessons.controller.addError(AuthFailure.expired);
    await t.pump();
    expect(left, isNull);
    lessons.cancel!.complete();
    await t.pump();
    expect(left, true);
  });

  testWidgets('leaving during start drains the write and skips send', (
    t,
  ) async {
    await open(t);
    lessons.starting = Completer();
    await tap(t, find.byTooltip('Send request'));
    await t.tap(find.byTooltip('Leave lesson'));
    await t.pump();
    expect(left, isNull);
    lessons.starting!.complete('thread');
    await t.pump();
    expect(left, false);
    expect(lessons.sends, isEmpty);
    expect(lessons.watches, isEmpty);
  });
}
