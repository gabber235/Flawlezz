import 'dart:async';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:file_selector/file_selector.dart' show XFile;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:learner/auth.dart';
import 'package:learner/lesson_session.dart';
import 'package:learner/lessons.dart';
import 'package:learner/scene_draft.dart';
import 'package:learner/scene_session.dart';
import 'package:learner_ui/library.dart';
import 'package:learner_ui/lesson_canvas.dart';
import 'package:learner_ui/lesson_ink.dart';
import 'package:learner_ui/lesson_notebook.dart';
import 'package:learner_ui/composition/audible_workbench.dart';
import 'package:learner_ui/composition/bench/circuit.dart';
import 'package:learner_ui/composition/network/surface.dart';
import 'package:learner_ui/question.dart';
import 'package:learner_ui/sign_in.dart';
import 'package:material_ui/material_ui.dart';
import 'package:visual_kit/test_fonts.dart';
import 'package:visual_kit/visual_kit.dart' show StagePalette, StageTheme;

import 'voice_fake.dart';

class _Lessons extends Fake with SilentLessons implements Lessons {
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

  final stops = <String>[];
  Exception? stopError;
  @override
  Future<void> stopReply(
    String threadId, {
    required bool home,
    required int order,
  }) async {
    expect(home, isFalse);
    stops.add(threadId);
    if (stopError case final error?) throw error;
  }

  SceneCheckpoint? savedScene;
  int sceneLoads = 0;
  bool sceneOffline = false;
  bool sceneConflict = false;
  final sceneSaves = <String>[];

  @override
  Future<SceneCheckpoint?> loadScene(String threadId) async {
    sceneLoads++;
    return savedScene;
  }

  @override
  Future<SceneReceipt> saveScene(
    String threadId, {
    required int expectedRevision,
    required String operationId,
    required String scene,
  }) async {
    sceneSaves.add(scene);
    if (sceneOffline) throw AuthFailure.unavailable;
    if (sceneConflict && savedScene!.revision != expectedRevision) {
      return (revision: savedScene!.revision, conflict: true);
    }
    return (revision: expectedRevision + 1, conflict: false);
  }

  late StreamController<List<Turn>> controller;
  Exception? rejection;
  final materials = <String?>[];
  bool loseResponse = false;
  Completer<void>? cancel;
  Completer<String>? starting;

  @override
  Future<String> start(String provider) async {
    starts.add(provider);
    return starting?.future ?? 'thread';
  }

  final finishes = <String>[];
  Object? finishError;
  Completer<void>? finishing, sending;

  @override
  Future<void> finish(String threadId) async {
    finishes.add(threadId);
    await finishing?.future;
    if (finishError case final error?) throw error;
  }

  @override
  Future<void> send(
    String threadId,
    String text, {
    String? picture,
    String? material,
    List<String> recordings = const [],
  }) async {
    expect(threadId, 'thread');
    sends.add(text);
    materials.add(material);
    await sending?.future;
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

Auth testAuth() => Auth(
  MockClient((_) async => fail('Unexpected request')),
  site: Uri.parse('https://example.test'),
  deployment: Uri.parse('https://api.example.test'),
);

Turn request(int order, String text, {String? material}) => (
  order: order,
  step: 0,
  text: text,
  activity: null,
  question: null,
  picture: null,
  material: material,
  streaming: false,
  speaker: Speaker.learner,
);
Turn reply(int order, String text, {bool live = false, int step = 1}) => (
  order: order,
  step: step,
  text: text,
  activity: null,
  question: null,
  picture: null,
  material: null,
  streaming: live,
  speaker: Speaker.tutor,
);

void main() {
  setUpAll(() async {
    await loadStageFonts('../packages/visual_kit/fonts');
    for (final family in [
      'AtkinsonHyperlegibleNext',
      'BricolageGrotesque',
      'ShantellSans',
    ]) {
      final bytes = File('ui/fonts/$family.ttf').readAsBytesSync();
      final font = FontLoader('packages/learner_ui/$family')
        ..addFont(Future.value(ByteData.sublistView(bytes)));
      await font.load();
    }
  });
  late _Lessons lessons;
  bool? left, done;
  Unsent? carried;
  late List<(String, String?)> kept;
  Future<void> open(
    WidgetTester t, {
    bool resume = false,
    bool wide = false,
    Future<void> Function(String)? onStarted,
    SceneMode scenes = SceneMode.off,
    SceneDrafts? drafts,
    SceneCheckpoint? savedScene,
    LibraryPicker? library,
    Unsent? opening,
  }) async {
    kept = [];
    lessons = _Lessons()..savedScene = savedScene;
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
          // The bird on the bench never stops moving by itself.
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(disableAnimations: scenes != SceneMode.off),
            child: child!,
          ),
          home: LessonSession(
            lessons: lessons,
            provider: 'trial',
            scenes: scenes,
            drafts: drafts,
            library: library,
            threadId: resume ? 'thread' : null,
            opening: resume
                ? opening
                : (text: 'Shadows', picture: null, material: null),
            keep: (id, unsent) => kept.add((id, unsent?.text)),
            onStarted: onStarted ?? (_) async {},
            onLeave: ({required expired, required finished, rejectedDraft}) {
              done = finished;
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

  group('a Library text in a lesson', () {
    final soil = (
      id: 'soil',
      title: 'Soil and water',
      characters: 2400,
      addedAt: DateTime(2026, 12, 3),
    );
    Widget picker({
      required ValueChanged<SavedSource> add,
      required VoidCallback back,
      required VoidCallback onExpired,
      required ValueChanged<Uint8List> showPage,
      List<XFile>? dropped,
    }) => Column(
      children: [
        TextButton(onPressed: () => add(soil), child: const Text('pick')),
        TextButton(onPressed: back, child: const Text('go back')),
      ],
    );
    final waiting = find.byTooltip('Remove from message');
    Future<void> choose(WidgetTester t) async {
      await tap(t, find.byTooltip('Add a picture or text'));
      await tap(t, find.text('Text from Library'));
    }

    Future<void> answered(WidgetTester t) async {
      await open(t, resume: true, wide: true, library: picker);
      lessons.controller.add([request(0, 'Hi'), reply(0, 'What next?')]);
      await t.pumpAndSettle();
    }

    testWidgets('waits with the draft, goes along once, and shows with it', (
      t,
    ) async {
      await answered(t);
      await t.enterText(find.byType(TextField), 'Why clay?');
      await choose(t);
      await tap(t, find.text('go back'));
      expect(waiting, findsNothing);
      await choose(t);
      await tap(t, find.text('pick'));
      expect(waiting, findsOneWidget);
      expect(find.text('Why clay?'), findsOneWidget);
      await tap(t, find.byTooltip('Send answer'));
      expect(lessons.sends, ['Why clay?']);
      expect(lessons.materials, ['soil']);

      lessons.controller.add([
        request(0, 'Hi'),
        reply(0, 'What next?'),
        request(1, 'Why clay?', material: 'Soil and water'),
        reply(1, 'It holds water.'),
      ]);
      await t.pumpAndSettle();
      expect(waiting, findsNothing);
      expect(find.text('Soil and water'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'And sand?');
      await t.pump();
      await tap(t, find.byTooltip('Send answer'));
      expect(lessons.materials, ['soil', null]);
    });

    testWidgets('system back closes the Library and keeps the lesson', (
      t,
    ) async {
      await open(
        t,
        resume: true,
        wide: true,
        library:
            ({
              required add,
              required back,
              required onExpired,
              required showPage,
              dropped,
            }) => LibraryStage(
              sources: [soil],
              payment: 'My key',
              attach: true,
              add: add,
              back: back,
              retry: () {},
              read: (_) async => 'Clay holds water.',
              pick: () async => null,
              save: (_, _) async => soil,
              delete: (_) async {},
            ),
      );
      lessons.controller.add([request(0, 'Hi'), reply(0, 'What next?')]);
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'Why clay?');
      await choose(t);
      await tap(t, find.text('Soil and water'));
      expect(find.text('Add to message'), findsOneWidget);
      // Escape goes back a page in the Library, and back closes it.
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(find.text('Add to message'), findsNothing);
      expect(find.text('Choose a text'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text('Choose a text'), findsNothing);
      expect(left, isNull);
      expect(find.text('Why clay?'), findsOneWidget);
    });

    testWidgets('can be taken away, or sent without words', (t) async {
      await answered(t);
      VoidCallback? send() => t
          .widget<IconButton>(
            find.ancestor(
              of: find.byTooltip('Send answer'),
              matching: find.byType(IconButton),
            ),
          )
          .onPressed;
      await choose(t);
      await tap(t, find.text('pick'));
      expect(send(), isNotNull);
      await tap(t, find.byTooltip('Remove from message'));
      expect(waiting, findsNothing);
      expect(send(), isNull);
      await choose(t);
      await tap(t, find.text('pick'));
      await tap(t, find.byTooltip('Send answer'));
      expect(lessons.sends, ['']);
      expect(lessons.materials, ['soil']);
    });

    testWidgets('that was deleted leaves the words to send', (t) async {
      await answered(t);
      await t.enterText(find.byType(TextField), 'Why clay?');
      await choose(t);
      await tap(t, find.text('pick'));
      lessons.rejection = MaterialFailure.removed;
      await tap(t, find.byTooltip('Send answer'));
      expect(waiting, findsNothing);
      expect(find.textContaining('This text was deleted'), findsOneWidget);
      expect(find.text('Why clay?'), findsOneWidget);
      lessons.rejection = null;
      await tap(t, find.byTooltip('Send answer'));
      expect(lessons.materials, ['soil', null]);
    });

    testWidgets('is not offered a fourth time', (t) async {
      await open(t, resume: true, wide: true, library: picker);
      lessons.controller.add([
        for (var i = 0; i < 3; i++) ...[
          request(i, 'Why?', material: 'Text $i'),
          reply(i, 'Because.'),
        ],
      ]);
      await t.pumpAndSettle();
      await choose(t);
      expect(find.text('pick'), findsNothing);
      expect(find.textContaining('already has three texts'), findsOneWidget);
    });

    testWidgets('goes along to a new lesson when this one is blocked', (
      t,
    ) async {
      await answered(t);
      await choose(t);
      await tap(t, find.text('pick'));
      lessons.rejection = LessonRejection.exhausted;
      await tap(t, find.byTooltip('Send answer'));
      expect(find.text('Soil and water'), findsOneWidget);
      await tap(t, find.text('Choose a connection'));
      expect(carried?.material, soil);
    });
  });

  testWidgets('a sketch made before the first send stays on the new lesson', (
    t,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    final drafts = SceneDrafts(testAuth(), 'learner');
    await open(t, drafts: drafts);
    await t.pumpAndSettle();
    final surface = find.byType(DeskSurface);
    final drawing = t.widget<DeskSurface>(surface).take;
    await t.drag(surface, const Offset(50, 20));
    await t.pumpAndSettle();
    expect(drawing.ink, hasLength(1));
    expect(lessons.starts, isEmpty);
    await tap(t, find.byTooltip('Send message'));
    lessons.controller.add([request(0, 'Shadows'), reply(0, 'How tall?')]);
    await t.pumpAndSettle();
    expect(t.widget<DeskSurface>(surface).take, same(drawing));
    expect((await drafts.network('thread').read()).current.ink, hasLength(1));
    expect(lessons.sends, ['Shadows']);
  });

  testWidgets('a live diagram waits for the pen and respects Undo on resume', (
    t,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    final drafts = SceneDrafts(testAuth(), 'learner');
    await open(t, resume: true, drafts: drafts, wide: true);
    final first = [
      request(0, 'Help me with forces'),
      reply(0, 'Draw a slope.'),
    ];
    lessons.controller.add(first);
    await t.pumpAndSettle();
    final surface = find.byType(DeskSurface);
    final original = t.widget<DeskSurface>(surface).take;
    final pen = await t.startGesture(t.getCenter(surface));
    await pen.moveBy(const Offset(90, -40));
    final diagram = StudyQuestion.tryParse({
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
    });
    expect(diagram, isNotNull);
    final next = [
      ...first,
      request(1, 'Draw a ramp'),
      (
        order: 1,
        step: 1,
        text: '',
        activity: null,
        question: diagram,
        picture: null,
        material: null,
        streaming: false,
        speaker: Speaker.tutor,
      ),
    ];
    lessons.controller.add(next);
    await t.pumpAndSettle();
    expect(t.widget<DeskSurface>(surface).take, same(original));
    await pen.up();
    await t.pumpAndSettle();
    expect(original.ink, hasLength(1));
    expect(find.text('Where would you draw the normal?'), findsOneWidget);
    final drawing = t.widget<DeskSurface>(surface).take;
    expect(drawing.notes.single.text, 'ramp');
    expect(drawing.ink.values.single, [
      const Offset(-260, 90),
      const Offset(240, -80),
    ]);
    await tap(t, find.byTooltip('Undo'));
    expect(drawing.notes, isEmpty);
    expect(drawing.ink, isEmpty);
    await t.pumpWidget(const SizedBox.shrink());
    await open(t, resume: true, drafts: drafts, wide: true);
    lessons.controller.add(next);
    await t.pumpAndSettle();
    expect(t.widget<DeskSurface>(surface).take.ink, isEmpty);
    final saved = await drafts.network('thread').read();
    expect(saved.takes, hasLength(2));
    expect(saved.takes.first.ink, hasLength(1));
    expect(lessons.sends, isEmpty);
  });

  testWidgets('a learner can start a network without waiting for a tool call', (
    t,
  ) async {
    await open(t, resume: true);
    lessons.controller.add([
      request(0, 'Networking'),
      reply(0, 'What would you connect?'),
    ]);
    await t.pumpAndSettle();
    await tap(t, find.byTooltip('Drawing actions'));
    await tap(t, find.text('New network'));
    expect(
      t.widget<DeskSurface>(find.byType(DeskSurface)).take.devices,
      hasLength(3),
    );
    expect(find.text('What would you connect?'), findsOneWidget);
    expect(lessons.sends, isEmpty);
  });

  testWidgets(
    'a tutor outage is applied once and the result is an editable draft',
    (t) async {
      FlutterSecureStorage.setMockInitialValues({});
      final drafts = SceneDrafts(testAuth(), 'learner');
      await open(t, resume: true, wide: true, drafts: drafts);
      final exercise = StudyQuestion.tryParse({
        'kind': 'network',
        'prompt': 'What still works?',
        'setup': 'outage',
      });
      expect(exercise, isNotNull);
      expect(
        StudyQuestion.tryParse({
          'kind': 'network',
          'prompt': 'Go',
          'setup': 'reset',
        }),
        isNull,
      );
      final turns = [
        request(1, 'Try a cable failure'),
        (
          order: 1,
          step: 1,
          text: '',
          activity: null,
          question: exercise,
          picture: null,
          material: null,
          streaming: false,
          speaker: Speaker.tutor,
        ),
      ];
      lessons.controller.add(turns);
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'My prediction');
      await tap(t, find.text('Open network'));
      expect(
        t.widget<DeskSurface>(find.byType(DeskSurface)).take.route,
        isEmpty,
      );
      await t.tap(find.byTooltip('Undo'));
      await t.pump();
      await t.tap(find.text('Wrap up'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      await t.tap(find.text('Add to reply'));
      await t.pump();
      // The board makes room for the longer answer.
      await t.pump();
      expect(find.text('Back to drawing'), findsOneWidget);
      expect(lessons.sends, isEmpty);
      expect(
        find.textContaining(
          'My prediction\nLaptop → Server → Database and back in 4 hops.',
        ),
        findsOneWidget,
      );
      await t.tap(find.text('Back to drawing'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      lessons.controller.add(turns);
      await t.pumpAndSettle();
      expect(find.textContaining('My prediction'), findsOneWidget);
      await t.pump();
      await t.pump(const Duration(milliseconds: 800));
      expect(t.widget<DeskSurface>(find.byType(DeskSurface)).take.hops, 4);
      expect((await drafts.network('thread').read()).takes, hasLength(2));
      expect(
        (await SceneDrafts(testAuth(), 'other').network('thread').read()).takes,
        hasLength(1),
      );
      expect((await drafts.network('other').read()).takes, hasLength(1));
      expect(await drafts.read('thread'), isNull);
    },
  );

  for (final wide in [false, true]) {
    testWidgets(
      'the canvas survives a reply and an offered network (wide=$wide)',
      (t) async {
        FlutterSecureStorage.setMockInitialValues({});
        final drafts = SceneDrafts(testAuth(), 'learner');
        await open(t, resume: true, wide: wide, drafts: drafts);
        final turns = [
          request(0, 'Where does it go?'),
          reply(0, 'Sketch a path.'),
        ];
        lessons.controller.add(turns);
        await t.pumpAndSettle();
        expect(find.byTooltip('Open lesson canvas'), findsNothing);
        expect(find.text('Conversation'), findsNothing);
        expect(find.text('Sketch a path.').hitTestable(), findsOneWidget);
        expect(find.byType(TextField).hitTestable(), findsOneWidget);
        Future<void> advance() async {
          await t.pump();
          await t.pump(const Duration(milliseconds: 900));
        }

        await advance();
        final surface = find.byType(DeskSurface);
        final original = t.widget<DeskSurface>(surface).take;
        expect(original.devices, isEmpty);
        final bird = find.byKey(const Key('move tutor writing'));
        final start = t.getTopLeft(bird);
        await t.drag(bird, const Offset(0, 60));
        await advance();
        expect(t.getTopLeft(bird).dy, greaterThan(start.dy));
        await t.dragFrom(t.getRect(surface).center, const Offset(45, 50));
        await advance();
        expect(original.ink, hasLength(1));
        await t.tap(find.byTooltip('Add note'));
        await advance();
        await t.enterText(
          find.byKey(const Key('note text')),
          'Private working',
        );
        await t.tap(find.text('Done'));
        await advance();
        if (!wide) {
          await t.tap(find.byType(TextField));
          t.view.viewInsets = const FakeViewPadding(bottom: 290);
          await advance();
        }
        await t.enterText(find.byType(TextField), 'Try a relay');
        await t.pump();
        await t.tap(find.byTooltip('Send answer'));
        await advance();
        expect(lessons.sends, ['Try a relay']);
        if (!wide) t.view.resetViewInsets();
        final nextTurns = [
          ...turns,
          request(1, 'Try a relay'),
          (
            order: 1,
            step: 1,
            text: '',
            activity: null,
            picture: null,
            material: null,
            streaming: false,
            speaker: Speaker.tutor,
            question: StudyQuestion.tryParse({
              'kind': 'network',
              'prompt': 'Trace the packet.',
              'setup': 'relay',
            }),
          ),
        ];
        lessons.controller.add(nextTurns);
        await advance();
        expect(t.widget<DeskSurface>(surface).take, same(original));
        await t.ensureVisible(find.text('Open network'));
        await t.tap(find.text('Open network'));
        await advance();
        await advance();
        expect(t.widget<DeskSurface>(surface).take.hops, 4);
        final saved = await drafts.network('thread').read();
        expect(saved.takes, hasLength(2));
        expect(saved.takes.first.notes.single.text, 'Private working');
        expect(saved.takes.first.ink, hasLength(1));
        expect(saved.finding, isNot(contains('Private working')));
        await t.tap(find.text('Wrap up'));
        await advance();
        await t.ensureVisible(find.byKey(const Key('open take 0')));
        await t.tap(find.byKey(const Key('open take 0')));
        await advance();
        expect(t.widget<DeskSurface>(surface).take, same(original));
        await t.tap(find.byTooltip('Add note'));
        await advance();
        await t.enterText(
          find.byKey(const Key('note text')),
          'I would add a second route.',
        );
        await advance();
        await t.tap(find.byTooltip('Add note to reply'));
        await advance();
        expect(
          find.text('I would add a second route.').hitTestable(),
          findsOneWidget,
        );
        lessons.controller.addError(AuthFailure.unavailable);
        await advance();
        await advance();
        await t.tap(find.text('Reconnect'));
        await advance();
        lessons.controller.add(nextTurns);
        await advance();
        expect(t.widget<DeskSurface>(surface).take, same(original));
        expect(find.text('I would add a second route.'), findsOneWidget);
        expect(lessons.sends, ['Try a relay']);
        await t.binding.handlePopRoute();
        await advance();
        expect(left, isFalse);
        expect(t.takeException(), isNull);
      },
    );
  }

  for (final wide in [false, true]) {
    testWidgets('one exchange, interrupted stream and notebook (wide=$wide)', (
      t,
    ) async {
      await open(t, wide: wide);
      expect(lessons.starts, isEmpty);
      expect(lessons.watches, isEmpty);
      expect(find.text('Shadows'), findsOneWidget);
      await tap(t, find.byTooltip('Send message'));
      expect(lessons.starts, ['trial']);
      final first = request(0, 'Shadows');
      lessons.controller.add([first, reply(0, 'Part.', live: true)]);
      await t.pumpAndSettle();
      expect(find.text('Part.'), findsOneWidget);
      expect(find.byTooltip('Send answer'), findsNothing);
      final old = lessons.controller;
      old.addError(AuthFailure.unavailable);
      await t.pumpAndSettle();
      expect(find.text('Part.'), findsOneWidget);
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
      await tap(
        t,
        find
            .descendant(
              of: find.byType(LessonNotebook),
              matching: find.byType(TextButton),
            )
            .first,
      );
      expect(find.byType(TextField), findsNothing);
      await tap(t, find.text('Back to current page'));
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
        expect(find.byTooltip('Send answer'), findsNothing);
        expect(t.widget<TextField>(find.byType(TextField)).readOnly, isTrue);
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
        expect(carried?.text, 'My answer');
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
      await tap(t, find.byTooltip('Send message'));
      expect(find.text(AuthFailure.storage.message), findsOneWidget);
      expect(lessons.sends, isEmpty);
      await tap(t, find.byTooltip('Send message'));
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

  testWidgets(
    'a dropped connection comes back by itself and keeps the answer',
    (t) async {
      await open(t, resume: true);
      final answered = [request(0, 'Question'), reply(0, 'Answer')];
      lessons.controller.add(answered);
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'Half an ans');
      lessons.controller.addError(AuthFailure.unavailable);
      await t.pump();
      expect(find.textContaining('Reconnecting'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'Half an answer');
      await t.tap(find.byTooltip('Send answer'));
      await t.pump();
      expect(lessons.sends, isEmpty);
      expect(lessons.watches, hasLength(1));
      // Still offline after two seconds, so the next try waits a bit longer.
      await t.pump(const Duration(seconds: 2));
      expect(lessons.watches, hasLength(2));
      expect(find.textContaining('Reconnecting'), findsOneWidget);
      lessons.controller.addError(AuthFailure.unavailable);
      await t.pump();
      await t.pump(const Duration(seconds: 3));
      expect(lessons.watches, hasLength(2));
      await t.pump(const Duration(seconds: 1));
      expect(lessons.watches, hasLength(3));
      lessons.controller.add(answered);
      await t.pump();
      await t.pump();
      expect(find.textContaining('Reconnecting'), findsNothing);
      expect(find.text('Half an answer'), findsOneWidget);
      await tap(t, find.byTooltip('Send answer'));
      expect(lessons.sends, ['Half an answer']);
      expect(lessons.retries, isEmpty);
    },
  );

  testWidgets('a phone keyboard leaves the question and the answer in view', (
    t,
  ) async {
    await open(t, resume: true);
    t.view.physicalSize = const Size(390, 760);
    await t.pump();
    lessons.controller.add([
      request(0, 'Shadows'),
      reply(
        0,
        '${List.filled(12, 'A shadow is where the light does not reach.').join(' ')}'
        '\n\nWhat makes it longer?',
      ),
    ]);
    await t.pumpAndSettle();
    final field = find.byType(TextField);
    await t.tap(field);
    t.view.viewInsets = FakeViewPadding(bottom: 300 * t.view.devicePixelRatio);
    for (var i = 0; i < 4; i++) {
      await t.pump();
    }
    await t.pumpAndSettle();
    void questionInView() {
      final words = t.getRect(
        find.descendant(
          of: find.byType(CanvasWriting),
          matching: find.byType(SingleChildScrollView),
        ),
      );
      expect(words.height, greaterThan(100));
      expect(words.bottom, lessThanOrEqualTo(t.getTopLeft(field).dy));
      // The question ends the reply.
      final last = t.getRect(find.textContaining('What makes it longer?'));
      expect(last.bottom, closeTo(words.bottom, 1));
    }

    questionInView();
    expect(t.getRect(field).bottom, lessThan(760 - 300));
    await t.enterText(field, 'One\nTwo\nThree');
    await t.pumpAndSettle();
    questionInView();
  });

  for (final wide in [false, true]) {
    testWidgets('the words use the room beside the bird (wide=$wide)', (
      t,
    ) async {
      await open(t, resume: true, wide: wide);
      lessons.controller.add([
        request(0, 'Shadows'),
        reply(0, 'What makes a shadow?'),
      ]);
      await t.pumpAndSettle();
      final bird = t.getRect(find.byKey(const Key('move tutor writing')));
      final sent = t.getRect(find.text('Shadows'));
      final words = t.getRect(find.text('What makes a shadow?'));
      expect(sent.left, greaterThan(bird.right));
      if (wide) {
        expect(words.left, sent.left);
      } else {
        expect(words.left, bird.left);
        expect(words.top, greaterThanOrEqualTo(bird.bottom));
      }
    });
  }

  testWidgets('new words come to where the learner is looking', (t) async {
    await open(t, resume: true, wide: true);
    final first = [request(0, 'Shadows'), reply(0, 'What makes a shadow?')];
    lessons.controller.add(first);
    await t.pumpAndSettle();
    final surface = find.byType(DeskSurface);
    final bird = find.byKey(const Key('move tutor writing'));
    final home = t.getTopLeft(bird);
    Future<void> pan(Offset by) async {
      final hand = await t.startGesture(
        t.getRect(surface).center,
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryButton,
      );
      await hand.moveBy(by / 2);
      await hand.moveBy(by / 2);
      await hand.up();
      await t.pumpAndSettle();
    }

    // Words that are still in view stay where the learner put them.
    await pan(const Offset(20, 40));
    final beside = t.getTopLeft(bird);
    expect(beside, isNot(home));
    final second = [...first, request(1, 'Light'), reply(1, 'And then?')];
    lessons.controller.add(second);
    await t.pumpAndSettle();
    expect(find.text('And then?'), findsOneWidget);
    expect(t.getTopLeft(bird), beside);

    await pan(const Offset(0, -900));
    expect(bird.hitTestable(), findsNothing);
    final camera = t.widget<DeskSurface>(surface).camera;
    final view = (camera.pan, camera.zoom);
    // Also when the learner looks elsewhere while the tutor is still thinking.
    final third = [...second, request(2, 'The sun moves')];
    lessons.controller.add(third);
    await t.pumpAndSettle();
    expect(t.getTopLeft(bird), home);
    expect((camera.pan, camera.zoom), view, reason: 'the drawing stays');
    await pan(const Offset(0, -900));
    final away = (camera.pan, camera.zoom);
    lessons.controller.add([...third, reply(2, 'How far?')]);
    await t.pumpAndSettle();
    expect(find.text('How far?').hitTestable(), findsOneWidget);
    expect(t.getTopLeft(bird), home);
    expect((camera.pan, camera.zoom), away, reason: 'the drawing stays');
  });

  testWidgets('a reply can be stopped, with or without words', (t) async {
    await open(t);
    await tap(t, find.byTooltip('Send message'));
    final asked = request(0, 'Shadows');
    lessons.controller.add([asked]);
    await t.pumpAndSettle();
    // A stop that did not arrive can be pressed again.
    lessons.stopError = AuthFailure.unavailable;
    await tap(t, find.byTooltip('Stop'));
    expect(find.text(stillWriting), findsOneWidget);
    lessons.stopError = null;
    await tap(t, find.byTooltip('Stop'));
    expect(lessons.stops, ['thread', 'thread']);
    // Told, but not confirmed yet: it says so, with nothing more to press.
    expect(find.text('Stopping…'), findsOneWidget);
    await tap(t, find.byTooltip('Stop'));
    expect(lessons.stops, hasLength(2));
    lessons.controller
      ..add([asked])
      ..addError(ReplyFailure.stopped);
    await t.pumpAndSettle();
    expect(find.byTooltip('Stop'), findsNothing);
    expect(find.text('You stopped this reply.'), findsOneWidget);
    // Waiting is over: the reply is not reported missing a minute later.
    await t.pump(const Duration(seconds: 61));
    expect(find.text('Try again'), findsNothing);
    await t.enterText(find.byType(TextField), 'Light');
    await t.pump();
    await tap(t, find.byTooltip('Send answer'));
    expect(lessons.sends, ['Shadows', 'Light']);
    expect(find.text('You stopped this reply.'), findsNothing);
    lessons.controller.add([
      asked,
      request(1, 'Light'),
      reply(1, 'Half a', live: true),
    ]);
    await t.pumpAndSettle();
    await tap(t, find.byTooltip('Stop'));
    lessons.controller.add([asked, request(1, 'Light'), reply(1, 'Half a')]);
    await t.pumpAndSettle();
    expect(find.text('Half a'), findsOneWidget);
    expect(find.byTooltip('Stop'), findsNothing);
    expect(find.text('You stopped this reply.'), findsNothing);
  });

  testWidgets('a lesson can be finished after an answer that never arrived', (
    t,
  ) async {
    await open(t, resume: true);
    final rows = [
      request(0, 'Shadows'),
      reply(0, 'Why?'),
      request(1, 'Light'),
      reply(1, 'And?'),
    ];
    lessons.controller.add(rows);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'Lost');
    await t.pump();
    lessons.loseResponse = true;
    await tap(t, find.byTooltip('Send answer'));
    lessons.controller.add(rows);
    await t.pumpAndSettle();
    expect(find.textContaining('may still arrive'), findsOneWidget);
    await tap(t, find.text('Notebook'));
    await tap(t, find.text('Wrap up'));
    await tap(t, find.text('Finish lesson'));
    expect(lessons.finishes, ['thread']);
  });

  testWidgets('finishing waits for an answer, and stays when it is refused', (
    t,
  ) async {
    await open(t, resume: true);
    lessons.controller.add([
      request(0, 'Shadows'),
      reply(0, 'Why?'),
      request(1, 'Light'),
      reply(1, 'And?'),
    ]);
    await t.pumpAndSettle();
    lessons
      ..sending = Completer()
      ..rejection = LessonRejection.exhausted;
    await t.enterText(find.byType(TextField), 'My answer');
    await t.pump();
    await t.tap(find.byTooltip('Send answer'));
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.text('Notebook'));
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.text('Wrap up'));
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.text('Finish lesson'));
    await t.pump();
    lessons.sending!.complete();
    await t.pump();
    await t.pumpAndSettle();
    expect(lessons.finishes, isEmpty);
    expect(left, isNull);
    expect(find.text('My answer'), findsOneWidget);
    expect(find.text(LessonRejection.exhausted.message), findsOneWidget);
  });

  testWidgets('beside the drawing a reply is followed from its end', (t) async {
    await open(t, resume: true, wide: true);
    String text(int n) => [
      for (var i = 0; i < n; i++) 'Paragraph $i says one more thing.',
    ].join('\n\n');
    Future<ScrollPosition> write(int n) async {
      lessons.controller.add([
        request(0, 'Shadows'),
        reply(0, text(n), live: true),
      ]);
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      await t.pump(const Duration(seconds: 1));
      return Scrollable.of(
        t.element(find.textContaining('Paragraph 0')),
      ).position;
    }

    await write(30);
    var place = await write(40);
    expect(place.pixels, 0);
    expect(place.maxScrollExtent, greaterThan(200));
    final words =
        t.getTopLeft(find.textContaining('Paragraph 0')) + const Offset(60, 60);
    await t.dragFrom(words, const Offset(0, -9000));
    await t.pump(const Duration(seconds: 1));
    place = await write(60);
    expect(place.extentAfter, 0);
    await t.dragFrom(words, const Offset(0, 300));
    await t.pump(const Duration(seconds: 1));
    final held = place.pixels;
    place = await write(80);
    expect(place.pixels, held);
  });

  testWidgets('the tutor writes until there is something to read', (t) async {
    await open(t, resume: true, wide: true);
    for (final part in ['The', 'The shadow', 'The shadow of a tree']) {
      lessons.controller.add([
        request(0, 'Shadows'),
        reply(0, part, live: true),
      ]);
      await t.pump();
      await t.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('The shadow'), findsNothing);
      expect(find.byType(WritingPencil).hitTestable(), findsWidgets);
      expect(
        t
            .widgetList<WritingPencil>(find.byType(WritingPencil))
            .where((pencil) => pencil.width > 44),
        isNotEmpty,
      );
    }
    lessons.controller.add([
      request(0, 'Shadows'),
      reply(0, 'The shadow of a tree moves.'),
    ]);
    await t.pumpAndSettle();
    expect(find.text('The shadow of a tree moves.'), findsOneWidget);
    expect(find.byType(WritingPencil), findsNothing);
  });

  testWidgets('after the Notebook a keyboard goes on with the answer', (
    t,
  ) async {
    await open(t, resume: true, wide: true);
    lessons.controller.add([request(0, 'Shadows'), reply(0, 'Why?')]);
    await t.pumpAndSettle();
    final field = t.widget<TextField>(find.byType(TextField)).focusNode!;
    await t.enterText(find.byType(TextField), 'Half');
    await tap(t, find.text('Notebook'));
    expect(field.hasFocus, isFalse);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
    expect(field.hasFocus, isTrue);
    expect(find.text('Half'), findsOneWidget);
  }, variant: TargetPlatformVariant.desktop());

  testWidgets('a stalled reply can reconnect without sending again', (t) async {
    await open(t);
    await tap(t, find.byTooltip('Send message'));
    lessons.controller.add([request(0, 'Shadows')]);
    await t.pump();
    await t.pump(const Duration(seconds: 61));
    await t.pump(const Duration(milliseconds: 300));
    expect(lessons.retries, isEmpty);
    await tap(t, find.text('Try again'));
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
      await tap(t, find.text('Try again'));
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

  testWidgets('leaving during start still delivers the first message', (
    t,
  ) async {
    await open(t);
    lessons.starting = Completer();
    await tap(t, find.byTooltip('Send message'));
    await t.tap(find.byTooltip('Leave lesson'));
    await t.pump();
    expect(left, isNull);
    lessons.starting!.complete('thread');
    await t.pump();
    await t.pump();
    expect(left, false);
    expect(lessons.sends, ['Shadows']);
  });

  testWidgets('leaving waits for an answer, and stays when it is refused', (
    t,
  ) async {
    await open(t, resume: true);
    lessons.controller.add([request(0, 'First'), reply(0, 'Next?')]);
    await t.pumpAndSettle();
    lessons
      ..sending = Completer()
      ..rejection = LessonRejection.exhausted;
    await t.enterText(find.byType(TextField), 'My answer');
    await t.pump();
    await t.tap(find.byTooltip('Send answer'));
    await t.pump();
    await t.tap(find.byTooltip('Leave lesson'));
    await t.pump();
    expect(left, isNull);
    lessons.sending!.complete();
    await t.pump();
    await t.pumpAndSettle();
    expect(left, isNull);
    expect(find.text('My answer'), findsOneWidget);
    expect(find.text(LessonRejection.exhausted.message), findsOneWidget);
    await t.tap(find.byTooltip('Leave lesson'));
    await t.pump();
    await t.pump();
    expect(left, false);
  });

  testWidgets('leaving keeps an unsent answer for the next visit', (t) async {
    await open(t, resume: true);
    lessons.controller.add([request(0, 'First'), reply(0, 'Next?')]);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'Half an answer');
    await t.pump();
    await t.tap(find.byTooltip('Leave lesson'));
    await t.pump();
    await t.pump();
    expect(left, false);
    expect(kept, [('thread', 'Half an answer')]);
    await t.pumpWidget(const SizedBox());

    await open(
      t,
      resume: true,
      opening: (text: 'Half an answer', picture: null, material: null),
    );
    lessons.controller.add([request(0, 'First'), reply(0, 'Next?')]);
    await t.pumpAndSettle();
    expect(find.text('Half an answer'), findsOneWidget);
    expect(lessons.sends, isEmpty);
  });

  group('when the app stops in the middle of an answer', () {
    late SceneDrafts drafts;
    setUp(() {
      FlutterSecureStorage.setMockInitialValues({});
      drafts = SceneDrafts(testAuth(), 'learner');
    });
    String answer(WidgetTester t) =>
        t.widget<TextField>(find.byType(TextField)).controller!.text;
    Future<void> visit(WidgetTester t, List<Turn> turns) async {
      await open(t, resume: true, drafts: drafts);
      lessons.controller.add(turns);
      await t.pumpAndSettle();
    }

    final asked = [request(0, 'First'), reply(0, 'Next?')];

    testWidgets('the words are back in the lesson', (t) async {
      await visit(t, asked);
      await t.enterText(find.byType(TextField), 'Because the light');
      await t.pump(const Duration(seconds: 1));
      await t.enterText(find.byType(TextField), 'Because the light bends');
      await t.pump(const Duration(seconds: 2));
      // Nothing is told to the lesson, as in a crash.
      await t.pumpWidget(const SizedBox());

      await visit(t, asked);
      expect(answer(t), 'Because the light bends');
      expect(lessons.sends, isEmpty);
    });

    testWidgets('an answer that did arrive is not offered again', (t) async {
      await visit(t, asked);
      await t.enterText(find.byType(TextField), 'It bends');
      await t.pump();
      await tap(t, find.byTooltip('Send answer'));
      await t.pumpWidget(const SizedBox());

      // It takes a moment to arrive, and by then the lesson went on elsewhere.
      await visit(t, asked);
      expect(answer(t), 'It bends');
      lessons.controller.add([
        ...asked,
        request(1, 'It bends'),
        reply(1, 'Why?'),
        request(2, 'Glass is slower'),
        reply(2, 'And then?'),
      ]);
      await t.pumpAndSettle();
      expect(answer(t), '');
      await t.pumpWidget(const SizedBox());
      await visit(t, asked);
      expect(answer(t), '');
    });

    testWidgets('the same answer to another question stays', (t) async {
      final again = [...asked, request(1, 'Yes'), reply(1, 'And now?')];
      await visit(t, again);
      await t.enterText(find.byType(TextField), 'Yes');
      await t.pump(const Duration(seconds: 2));
      await t.pumpWidget(const SizedBox());
      await visit(t, again);
      expect(answer(t), 'Yes');
    });

    testWidgets('a sent answer leaves nothing on the device', (t) async {
      await visit(t, asked);
      await t.enterText(find.byType(TextField), 'It bends');
      await t.pump(const Duration(seconds: 2));
      await tap(t, find.byTooltip('Send answer'));
      lessons.controller.add([...asked, request(1, 'It bends')]);
      await t.pump();
      await t.pump();
      expect(await testAuth().storage.readAll(), isEmpty);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('signing out and deleting the lesson remove the words', (
      t,
    ) async {
      for (final remove in [
        () => drafts.forget('thread'),
        () => drafts.forgetAll(),
      ]) {
        await visit(t, asked);
        await t.enterText(find.byType(TextField), 'It bends');
        await t.pump(const Duration(seconds: 2));
        await t.pumpWidget(const SizedBox());
        expect(await testAuth().storage.readAll(), isNotEmpty);
        await remove();
        expect(await testAuth().storage.readAll(), isEmpty);
      }
    });

    testWidgets('another account does not get the words', (t) async {
      await visit(t, asked);
      await t.enterText(find.byType(TextField), 'It bends');
      await t.pump(const Duration(seconds: 2));
      await t.pumpWidget(const SizedBox());
      drafts = SceneDrafts(testAuth(), 'someone else');
      await visit(t, asked);
      expect(answer(t), '');
    });
  });

  testWidgets('an answer that arrived after leaving is not offered again', (
    t,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    final drafts = SceneDrafts(testAuth(), 'learner');
    await open(t, resume: true, drafts: drafts);
    lessons.controller.add([request(0, 'First'), reply(0, 'Next?')]);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'My answer');
    await t.pump();
    await tap(t, find.byTooltip('Send answer'));
    await t.pumpWidget(const SizedBox());
    await open(
      t,
      resume: true,
      drafts: drafts,
      opening: (text: 'My answer', picture: null, material: null),
    );
    lessons.controller.add([
      request(0, 'First'),
      reply(0, 'Next?'),
      request(1, 'My answer'),
      reply(1, 'Why?'),
    ]);
    await t.pumpAndSettle();
    expect(t.widget<TextField>(find.byType(TextField)).controller!.text, '');
  });

  testWidgets('a stopped reply never locks an answer that may still arrive', (
    t,
  ) async {
    await open(t, resume: true);
    final before = [request(0, 'First')];
    lessons.controller.add([...before, reply(0, 'Next?')]);
    await t.pumpAndSettle();
    lessons.loseResponse = true;
    await t.enterText(find.byType(TextField), 'My answer');
    await t.pump();
    await tap(t, find.byTooltip('Send answer'));
    lessons.loseResponse = false;
    lessons.controller
      ..add(before)
      ..addError(ReplyFailure.stopped);
    await t.pumpAndSettle();
    expect(find.text('You stopped this reply.'), findsNothing);
    expect(t.widget<TextField>(find.byType(TextField)).readOnly, isFalse);
    expect(find.text('My answer'), findsOneWidget);
    await tap(t, find.byTooltip('Send answer'));
    expect(lessons.sends, ['My answer', 'My answer']);
  });

  /// The lesson shows a spinner once it is closing, so it never settles.
  Future<void> leaveWith(WidgetTester t, Finder button) async {
    await t.tap(button);
    for (var i = 0; i < 10 && left == null; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  final answered = [request(0, 'Circuits'), reply(0, 'What do you see?')];
  String turned() => (newBench()..edit({'dial': dialAt(5)})).save();
  String text(WidgetTester t) =>
      t.widget<TextField>(find.byType(TextField)).controller!.text;
  Future<void> openBench(WidgetTester t) async {
    await tap(t, find.byTooltip('Open the circuit demo'));
    await t.pumpAndSettle();
  }

  AudibleWorkbench bench(WidgetTester t) =>
      t.widget(find.byType(AudibleWorkbench, skipOffstage: false));

  testWidgets('without the switch a lesson has no bench', (t) async {
    await open(t, resume: true);
    lessons.controller.add(answered);
    await t.pumpAndSettle();
    expect(find.byTooltip('Open the circuit demo'), findsNothing);
    expect(lessons.sceneLoads, 0);
  });

  for (final wide in [false, true]) {
    testWidgets('one bench stays alive across turns (wide=$wide)', (t) async {
      await open(t, resume: true, wide: wide, scenes: SceneMode.live);
      lessons.controller.add(answered);
      await t.pumpAndSettle();
      expect(lessons.sceneLoads, 0);
      await openBench(t);
      expect(lessons.sceneLoads, 1);
      final state = t.state(find.byType(AudibleWorkbench));
      bench(t).onSave!(turned());
      await t.pumpAndSettle();
      expect(lessons.sceneSaves, [turned()]);
      expect(find.text('Saved'), findsOneWidget);
      expect(
        find.byTooltip('Circuit demo. Replies are scripted and use no credit.'),
        findsOneWidget,
      );

      await t.enterText(find.byType(TextField), 'I think');
      await tap(t, find.text('Add reading to answer'));
      expect(
        text(t),
        'I think\nOn my bench the meter reads 1.00 A with the dial at 5.0 Ω.',
      );
      expect(lessons.sends, isEmpty);

      await tap(t, find.byTooltip('Back to the lesson'));
      expect(find.byType(AudibleWorkbench), findsNothing);
      lessons.controller.add([...answered, reply(1, 'And now?')]);
      await t.pumpAndSettle();
      await openBench(t);
      expect(t.state(find.byType(AudibleWorkbench)), same(state));
      expect(lessons.sceneLoads, 1);
      await leaveWith(t, find.byTooltip('Leave lesson'));
      expect(left, isFalse);
    });
  }

  for (final wide in [false, true]) {
    group('ending a lesson (wide=$wide)', () {
      final worked = [
        request(0, 'Shadows'),
        reply(0, 'Where does the light stop?'),
        request(1, 'At the edge of the ball'),
        reply(1, 'And behind the edge?'),
      ];

      Future<void> wrapUp(WidgetTester t) async {
        await open(t, resume: true, wide: wide);
        lessons.controller.add(worked);
        await t.pumpAndSettle();
        if (!wide) await tap(t, find.text('Notebook'));
        await tap(t, find.text('Wrap up'));
      }

      testWidgets('waits for something to look back on', (t) async {
        await open(t, resume: true, wide: wide);
        lessons.controller.add(worked.take(2).toList());
        await t.pumpAndSettle();
        if (!wide) await tap(t, find.text('Notebook'));
        expect(find.text('Wrap up'), findsNothing);
      });

      if (!wide) {
        testWidgets('is offered in the menu of the drawing too', (t) async {
          await open(t, resume: true, wide: wide);
          lessons.controller.add(worked);
          await t.pumpAndSettle();
          await tap(t, find.byTooltip('Drawing actions'));
          expect(find.text('Drawing help'), findsOneWidget);
          await tap(t, find.text('Wrap up'));
          expect(find.text('Your work'), findsOneWidget);
        });
      }

      testWidgets('shows the work and goes home when finished', (t) async {
        await wrapUp(t);
        expect(find.text('Your work'), findsOneWidget);
        expect(find.text('At the edge of the ball'), findsWidgets);
        expect(lessons.finishes, isEmpty);
        await leaveWith(t, find.text('Finish lesson'));
        expect(lessons.finishes, ['thread']);
        expect(done, isTrue);
        expect(left, isFalse);
      });

      testWidgets('waits for an answer that is still being sent', (t) async {
        await open(t, resume: true, wide: wide);
        lessons.controller.add(worked);
        await t.pumpAndSettle();
        final sending = lessons.sending = Completer<void>();
        await t.enterText(find.byType(TextField), 'One more');
        await t.pump();
        await t.tap(find.byTooltip('Send answer'));
        Future<void> press(String label) async {
          await t.tap(find.text(label));
          await t.pump(const Duration(milliseconds: 600));
          await t.pump(const Duration(milliseconds: 600));
        }

        if (!wide) await press('Notebook');
        await press('Wrap up');
        await press('Finish lesson');
        expect(lessons.sends, ['One more']);
        expect(lessons.finishes, isEmpty);
        sending.complete();
        for (var i = 0; i < 10 && left == null; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        expect(lessons.finishes, ['thread']);
        expect(done, isTrue);
      });

      testWidgets('leaving while it finishes reports what happened', (t) async {
        await wrapUp(t);
        final answer = lessons.finishing = Completer<void>();
        await t.tap(find.text('Finish lesson'));
        await t.pump();
        await t.tap(find.byTooltip('Leave lesson'));
        await t.pump(const Duration(milliseconds: 300));
        expect(left, isNull);
        answer.completeError(AuthFailure.unavailable);
        for (var i = 0; i < 10 && left == null; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        expect(left, isFalse);
        expect(done, isFalse);
      });

      testWidgets('back returns to the work', (t) async {
        await wrapUp(t);
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        expect(find.text('Your work'), findsNothing);
        expect(left, isNull);
        expect(lessons.finishes, isEmpty);
      });

      testWidgets('a failure keeps the lesson open to try again', (t) async {
        await wrapUp(t);
        lessons.finishError = AuthFailure.unavailable;
        await tap(t, find.text('Finish lesson'));
        expect(
          find.text('Couldn’t finish the lesson. Try again.'),
          findsOneWidget,
        );
        expect(left, isNull);
        lessons.finishError = null;
        await leaveWith(t, find.text('Try again'));
        expect(lessons.finishes, hasLength(2));
        expect(left, isFalse);
      });
    });
  }

  testWidgets('typing goes on after drawing, spaces included', (t) async {
    await open(t, resume: true, wide: true);
    lessons.controller.add(answered);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'The answer');
    await t.drag(find.byType(DeskSurface), const Offset(60, 30));
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.space, character: ' ');
    await t.pump();
    expect(text(t), 'The answer ');
  });

  testWidgets('a long question stays in sight over a drawing', (t) async {
    await open(t, resume: true, wide: true);
    lessons.controller.add([
      request(0, 'Shadows'),
      reply(0, 'First paragraph.\n\n' * 6 + 'How tall is the tree?'),
    ]);
    await t.pumpAndSettle();
    await t.drag(find.byType(DeskSurface), const Offset(60, 30));
    await t.pumpAndSettle();
    final words = find.descendant(
      of: find.byType(CanvasWriting),
      matching: find.byType(Scrollable),
    );
    final scroll = t.state<ScrollableState>(words.first).position;
    expect(scroll.maxScrollExtent, 0);
  });

  testWidgets('system back returns from the bench before leaving', (t) async {
    await open(t, resume: true, scenes: SceneMode.live);
    lessons.controller.add(answered);
    await t.pumpAndSettle();
    await openBench(t);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(left, isNull);
    expect(find.byType(AudibleWorkbench), findsNothing);
  });

  testWidgets('rollback shows saved work and writes nothing', (t) async {
    await open(
      t,
      resume: true,
      scenes: SceneMode.readOnly,
      savedScene: (revision: 2, scene: turned()),
    );
    lessons.controller.add(answered);
    await t.pumpAndSettle();
    await openBench(t);
    expect(bench(t).readOnly, isTrue);
    expect(bench(t).initialScene, turned());
    bench(t).onSave!(newBench().save());
    await t.pumpAndSettle();
    expect(lessons.sceneSaves, isEmpty);
  });

  testWidgets('rollback offers no new bench', (t) async {
    await open(t, resume: true, scenes: SceneMode.readOnly);
    lessons.controller.add(answered);
    await t.pumpAndSettle();
    await openBench(t);
    expect(find.text('This lesson has no saved bench.'), findsOneWidget);
    expect(find.byType(AudibleWorkbench), findsNothing);
  });

  testWidgets('a bench this version cannot show is never replaced', (t) async {
    await open(
      t,
      resume: true,
      scenes: SceneMode.live,
      savedScene: (
        revision: 2,
        scene: turned().replaceAll('meter@1', 'meter@2'),
      ),
    );
    lessons.controller.add(answered);
    await t.pumpAndSettle();
    await openBench(t);
    expect(find.textContaining('kept as it is'), findsOneWidget);
    expect(find.byType(AudibleWorkbench), findsNothing);
    expect(lessons.sceneSaves, isEmpty);
  });

  testWidgets('adding a reading never hides that the bench is unsaved', (
    t,
  ) async {
    await open(t, resume: true, scenes: SceneMode.live);
    lessons.controller.add(answered);
    await t.pumpAndSettle();
    await openBench(t);
    lessons.sceneOffline = true;
    bench(t).onSave!(turned());
    await t.pump();
    await tap(t, find.text('Add reading to answer'));
    expect(find.textContaining('It isn’t sent yet'), findsOneWidget);
    expect(find.textContaining('Not saved yet'), findsOneWidget);
    lessons.sceneOffline = false;
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    expect(find.text('Saved'), findsOneWidget);
  });

  testWidgets('a conflict shows both benches before anything is chosen', (
    t,
  ) async {
    await open(t, resume: true, wide: true, scenes: SceneMode.live);
    lessons.controller.add(answered);
    await t.pumpAndSettle();
    await openBench(t);
    final mine = t.state(find.byType(AudibleWorkbench));
    // The same reading on both sides, but another prediction.
    final theirs =
        (newBench()..edit({
              'guess': sketchOf(const {4: 1.5}),
            }))
            .save();
    lessons
      ..savedScene = (revision: 1, scene: theirs)
      ..sceneConflict = true;
    final draft =
        (newBench()..edit({
              'guess': sketchOf(const {4: 3}),
            }))
            .save();
    bench(t).onSave!(draft);
    await t.pumpAndSettle();
    await tap(t, find.text('Look at the saved bench'));
    final shown = t.widget<AudibleWorkbench>(find.byType(AudibleWorkbench));
    expect(shown.initialScene, theirs);
    expect(shown.readOnly, isTrue);
    expect(lessons.sceneSaves, [draft]);
    await tap(t, find.text('Look at mine'));
    expect(t.state(find.byType(AudibleWorkbench)), same(mine));
    await tap(t, find.text('Look at the saved bench'));
    await tap(t, find.text('Use the saved bench'));
    expect(bench(t).initialScene, theirs);
    expect(bench(t).readOnly, isFalse);
    expect(lessons.sceneSaves, [draft]);
  });

  for (final reopen in [false, true]) {
    testWidgets('unsaved work waits on this device (discarded=${!reopen})', (
      t,
    ) async {
      FlutterSecureStorage.setMockInitialValues({'other': 'untouched'});
      final drafts = SceneDrafts(testAuth(), 'me');
      Future<void> start() async {
        await open(t, resume: true, scenes: SceneMode.live, drafts: drafts);
        lessons.controller.add(answered);
        await t.pumpAndSettle();
        await openBench(t);
      }

      await start();
      lessons.sceneOffline = true;
      bench(t).onSave!(turned());
      await t.pump();
      await tap(t, find.byTooltip('Leave lesson'));
      await tap(t, find.text('Stay'));
      expect(left, isNull);
      expect(find.byType(AudibleWorkbench), findsOneWidget);
      await tap(t, find.byTooltip('Leave lesson'));
      final attempts = lessons.sceneSaves.length;
      lessons.sceneOffline = false;
      await t.pump(const Duration(minutes: 2));
      expect(lessons.sceneSaves, hasLength(attempts));
      await leaveWith(t, find.text(reopen ? 'Leave' : 'Discard changes'));
      expect(left, isFalse);
      await t.pumpWidget(const SizedBox());

      await start();
      expect(bench(t).initialScene, reopen ? turned() : null);
      expect(lessons.sceneSaves, [if (reopen) turned()]);
      expect(await drafts.read('thread'), isNull);
      expect(await const FlutterSecureStorage().readAll(), {
        'other': 'untouched',
      });
    });
  }

  testWidgets('leaving asks before dropping a bench that cannot be saved', (
    t,
  ) async {
    await open(t, resume: true, scenes: SceneMode.live);
    lessons.controller.add(answered);
    await t.pumpAndSettle();
    await openBench(t);
    lessons.sceneOffline = true;
    bench(t).onSave!(turned());
    await t.pump();
    await tap(t, find.byTooltip('Leave lesson'));
    expect(find.textContaining('will be lost'), findsOneWidget);
    lessons.controller.addError(AuthFailure.expired);
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Stay'), findsNothing);
    expect(left, isTrue);
  });
}
