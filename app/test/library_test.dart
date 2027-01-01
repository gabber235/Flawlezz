import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:learner/auth.dart';
import 'package:learner/library.dart';
import 'package:learner_ui/lesson_key.dart';
import 'package:learner_ui/library.dart';
import 'package:learner_ui/library_books.dart';
import 'package:learner_ui/library_page.dart';
import 'package:learner_ui/memory_paper.dart';
import 'package:learner_ui/study.dart';
import 'package:material_ui/material_ui.dart';

const offline = 'Couldn’t reach Flawlezz.';

SavedSource source(String id, String title, [int characters = 2400]) => (
  id: id,
  title: title,
  characters: characters,
  addedAt: DateTime(2026, 12, 3),
);

/// Holds the sources the way the app does. Set [hold] to keep the next calls
/// waiting, and [failure] to fail them.
class Library extends StatefulWidget {
  const Library({
    super.key,
    this.draft,
    this.error,
    this.limits,
    this.adding = false,
  });
  final bool adding;
  final SourceDraft? draft;
  final String? error;
  final SourceLimits? limits;

  @override
  State<Library> createState() => LibraryState();
}

class LibraryState extends State<Library> {
  List<SavedSource>? sources = [
    source('a', 'Soil and water'),
    source('b', 'Tree species'),
  ];
  final reads = <String, Completer<String>>{};
  final saves = <(SourceDraft, String)>[],
      lessons = <(String, String, String)>[];
  final deletes = <String>[], added = <String>[];
  final kept = <(SourceFile, String)>[];
  Completer<List<ReadSource>>? picker;
  Completer<void>? hold;
  LibraryFailure? failure;
  int exits = 0, retries = 0, picks = 0;

  List<ReadSource> dropped = const [];

  void put(List<SavedSource>? next) => setState(() => sources = next);
  void drop(List<SourceFile> files) =>
      setState(() => dropped = [for (final file in files) () async => file]);

  Future<void> reach() async {
    await hold?.future;
    if (failure case final reason?) throw reason;
  }

  @override
  Widget build(BuildContext context) => LibraryStage(
    sources: sources,
    error: widget.error,
    payment: 'My Anthropic key',
    limits:
        widget.limits ??
        (title: 120, text: 40000, sources: 100, total: 1000000),
    draft: widget.draft,
    dropped: dropped,
    back: () => exits++,
    retry: () => retries++,
    read: (source) => (reads[source.id] = Completer()).future,
    pick: () {
      picks++;
      return (picker = Completer()).future;
    },
    save: (draft, key) async {
      saves.add((draft, key));
      await reach();
      final saved = source('new', draft.title, draft.text.runes.length);
      put([saved, ...?sources]);
      return saved;
    },
    keep: (file, key) async {
      kept.add((file, key));
      await reach();
      final saved = source('kept${kept.length}', file.title, 0);
      put([saved, ...?sources]);
      return saved;
    },
    delete: (source) async {
      deletes.add(source.id);
      await reach();
      put([
        for (final row in sources!)
          if (row.id != source.id) row,
      ]);
    },
    add: widget.adding
        ? (sources) => added.addAll(sources.map((s) => s.id))
        : null,
    study: widget.adding
        ? null
        : (source, key, ask) async {
            lessons.add((source.id, key, ask));
            await reach();
          },
  );
}

void main() {
  Future<LibraryState> show(
    WidgetTester t, {
    Library library = const Library(),
    List<SavedSource>? Function(List<SavedSource>?)? sources,
    Size size = const Size(1280, 900),
    double text = 1,
    bool still = true,
    bool dark = false,
  }) async {
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: Study(dark).theme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(text),
            disableAnimations: still,
          ),
          child: child!,
        ),
        home: library,
      ),
    );
    final state = t.state<LibraryState>(find.byType(Library));
    if (sources != null) state.put(sources(state.sources));
    await t.pump();
    return state;
  }

  Future<void> tap(WidgetTester t, Finder target) async {
    await t.ensureVisible(target);
    await t.pump();
    await t.tap(target);
    await t.pumpAndSettle();
  }

  Finder key(String label) => find.widgetWithText(LessonKey, label);
  VoidCallback? pressed(WidgetTester t, String label) =>
      t.widget<LessonKey>(key(label)).onPressed;
  Finder field(String label) => find.widgetWithText(TextField, label);
  String value(WidgetTester t, String label) =>
      t.widget<TextField>(field(label)).controller!.text;

  Future<LibraryState> open(WidgetTester t, {bool still = true}) async {
    final library = await show(t, still: still);
    await tap(t, find.text('Soil and water'));
    library.reads['a']!.complete('Clay holds water.');
    await t.pumpAndSettle();
    return library;
  }

  Future<void> write(WidgetTester t, String title, String text) async {
    await tap(t, find.text('Paste text'));
    await t.enterText(field('Title'), title);
    await t.enterText(field('Text'), text);
    await t.pump();
  }

  Future<void> systemBack(WidgetTester t) async {
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
  }

  group('the shelf', () {
    testWidgets('lists sources, and a longer one is a thicker book', (t) async {
      await show(
        t,
        sources: (_) => [source('a', 'Short', 900), source('b', 'Long', 39000)],
      );
      expect(find.text('About 1 min to read'), findsOneWidget);
      expect(find.text('About 33 min to read'), findsOneWidget);
      double height(String title) => t
          .getSize(
            find
                .ancestor(of: find.text(title), matching: find.byType(InkWell))
                .first,
          )
          .height;
      expect(height('Long'), greaterThan(height('Short')));
    });

    for (final size in [const Size(1280, 900), const Size(390, 800)]) {
      testWidgets('opens where it was left (${size.width.round()})', (t) async {
        await show(
          t,
          size: size,
          sources: (_) => [
            for (var i = 0; i < 40; i++) source('$i', 'Text $i'),
          ],
        );
        final text = find.text('Text 30');
        await t.ensureVisible(text);
        await t.pumpAndSettle();
        final place = t.getTopLeft(text);
        await tap(t, text);
        expect(text.evaluate().length, lessThan(3));
        await systemBack(t);
        expect(t.getTopLeft(text), place);
      });
    }

    testWidgets('an empty one invites the first material', (t) async {
      await show(t, sources: (_) => []);
      expect(find.textContaining('Add a file or paste text'), findsOneWidget);
      await tap(t, find.text('Paste text'));
      expect(field('Text'), findsOneWidget);
    });

    testWidgets('loading offers nothing to press but Home', (t) async {
      final library = await show(t, sources: (_) => null);
      expect(find.byType(LessonKey), findsNothing);
      await t.tap(find.text('Home'));
      expect(library.exits, 1);
    });

    testWidgets('a failed load can be tried again', (t) async {
      final library = await show(
        t,
        library: const Library(error: offline),
        sources: (_) => null,
      );
      expect(find.text(offline), findsOneWidget);
      await tap(t, find.text('Try again'));
      expect(library.retries, 1);
    });

    testWidgets('a full library says why nothing can be added', (t) async {
      await show(
        t,
        library: const Library(
          limits: (title: 120, text: 40000, sources: 2, total: 1000000),
        ),
      );
      expect(pressed(t, 'Paste text'), isNull);
      expect(find.textContaining('up to 2 documents'), findsOneWidget);
    });
  });

  group('reading', () {
    testWidgets('shows the whole text, selectable and as saved', (t) async {
      final library = await show(t);
      await tap(t, find.text('Soil and water'));
      expect(pressed(t, 'Start lesson'), isNull);
      const text = '# Clay\n\nHolds water.\n```\n# not a heading\n```\nEnd';
      library.reads['a']!.complete(text);
      await t.pumpAndSettle();
      final shown = t.widget<SelectableText>(find.byType(SelectableText));
      // What is selected and copied, and what is read aloud.
      expect(shown.textSpan!.toPlainText(includeSemanticsLabels: false), text);
      expect(shown.textSpan!.toPlainText(), startsWith('Clay\n'));
      final headings = [
        for (final span in shown.textSpan!.children!.cast<TextSpan>())
          if (span.style != null) span.toPlainText(),
      ];
      expect(headings, ['Clay\n']);
    });

    testWidgets('a text that arrives late never shows in another source', (
      t,
    ) async {
      final library = await show(t);
      await tap(t, find.text('Soil and water'));
      await tap(t, find.text('Library'));
      await tap(t, find.text('Tree species'));
      library.reads['a']!.complete('Clay holds water.');
      await t.pumpAndSettle();
      expect(find.byType(SourceText), findsNothing);
      library.reads['b']!.complete('Oak and beech.');
      await t.pumpAndSettle();
      expect(
        t.widget<SourceText>(find.byType(SourceText)).text,
        'Oak and beech.',
      );
    });

    testWidgets('a failed read is tried again in place', (t) async {
      final library = await show(t);
      await tap(t, find.text('Soil and water'));
      library.reads['a']!.completeError(const LibraryFailure(offline));
      await t.pumpAndSettle();
      expect(find.text(offline), findsOneWidget);
      expect(pressed(t, 'Start lesson'), isNull);
      await tap(t, find.text('Try again'));
      library.reads['a']!.complete('Clay holds water.');
      await t.pumpAndSettle();
      expect(find.text(offline), findsNothing);
      expect(find.byType(SourceText), findsOneWidget);
    });
  });

  group('studying', () {
    testWidgets('names who pays, and starts one lesson however often it is '
        'pressed', (t) async {
      final library = await open(t);
      expect(find.text('Uses my Anthropic key.'), findsOneWidget);
      library.hold = Completer();
      final press = pressed(t, 'Start lesson')!;
      press();
      press();
      await t.pump();
      expect(pressed(t, 'Starting…'), isNull);
      await systemBack(t);
      expect(find.byType(SourceText), findsOneWidget);
      library.hold!.complete();
      await t.pumpAndSettle();
      // It stays locked: the lesson takes over from here.
      press();
      await t.pump();
      expect(library.lessons, hasLength(1));
      expect(pressed(t, 'Starting…'), isNull);
    });

    testWidgets('a lesson that did not start is retried under its key', (
      t,
    ) async {
      final library = await open(t);
      library.failure = const LibraryFailure(
        'You’ve used all your trial credit.',
      );
      await tap(t, key('Start lesson'));
      expect(find.text('You’ve used all your trial credit.'), findsOneWidget);
      library.failure = null;
      await tap(t, key('Start lesson'));
      final [first, second] = library.lessons;
      expect(second, first);
      expect(first.$2, matches(r'^[A-Za-z0-9_-]{24}$'));
    });
  });

  group('saying what to study', () {
    const label = 'Message to your tutor (optional)';

    testWidgets('goes along, and other words start another lesson', (t) async {
      final library = await open(t);
      library.failure = const LibraryFailure(offline);
      await t.enterText(field(label), ' Why does clay swell?\n');
      await tap(t, key('Start lesson'));
      // The words stay to try again with.
      expect(find.textContaining('Why does clay swell?'), findsOneWidget);
      await tap(t, key('Start lesson'));
      await t.enterText(field(label), 'And sand?');
      await tap(t, key('Start lesson'));
      final [first, again, other] = library.lessons;
      expect((first.$1, first.$3), ('a', 'Why does clay swell?'));
      expect(again, first);
      expect(other.$3, 'And sand?');
      expect(other.$2, isNot(first.$2));
    });

    testWidgets('a question about one source is not about the next', (t) async {
      final library = await open(t);
      await t.enterText(field(label), 'Why does clay swell?');
      await tap(t, find.text('Library'));
      await tap(t, find.text('Tree species'));
      library.reads['b']!.complete('Oak and beech.');
      await t.pumpAndSettle();
      await tap(t, key('Start lesson'));
      expect(library.lessons.single, ('b', library.lessons.single.$2, ''));
    });
  });

  group('deleting', () {
    testWidgets('says what stays behind, and only then deletes', (t) async {
      final library = await open(t);
      await tap(t, find.text('Delete document'));
      expect(find.textContaining('no longer be able to read'), findsOneWidget);
      expect(library.deletes, isEmpty);
      await tap(t, find.text('Keep it'));
      expect(key('Start lesson'), findsOneWidget);
      await tap(t, find.text('Delete document'));
      final press = pressed(t, 'Delete document')!;
      press();
      press();
      await t.pumpAndSettle();
      expect(library.deletes, ['a']);
      expect(find.text('Soil and water'), findsNothing);
      expect(find.text('Tree species'), findsOneWidget);
      expect(find.text('Deleted from your Library.'), findsOneWidget);
    });

    testWidgets('a failure keeps the source and the question', (t) async {
      final library = await open(t);
      library.failure = const LibraryFailure(offline);
      await tap(t, find.text('Delete document'));
      await tap(t, key('Delete document'));
      expect(find.text(offline), findsOneWidget);
      expect(find.byType(SourceText), findsOneWidget);
      library.failure = null;
      await tap(t, key('Delete document'));
      expect(library.deletes, ['a', 'a']);
      expect(find.byType(BookPile), findsOneWidget);
    });

    testWidgets('the book leaves the pile once', (t) async {
      await open(t, still: false);
      await tap(t, find.text('Delete document'));
      await t.tap(key('Delete document'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 200));
      expect(find.byType(NoteDeparture), findsOneWidget);
      await t.pump(const Duration(seconds: 1));
      await t.pump();
      expect(find.byType(NoteDeparture), findsNothing);
      expect(find.text('Soil and water'), findsNothing);
    });
  });

  group('adding', () {
    testWidgets('pasted text is saved once, as plain text', (t) async {
      final library = await show(t);
      await write(
        t,
        '  Plant   roots ',
        '\n\u0007Roots drink.\r\nLeaves breathe. ',
      );
      library.hold = Completer();
      final press = pressed(t, 'Save to library')!;
      press();
      press();
      await t.pump();
      expect(pressed(t, 'Saving…'), isNull);
      await systemBack(t);
      library.hold!.complete();
      await t.pumpAndSettle();
      expect(library.saves.single.$1, (
        title: 'Plant roots',
        text: 'Roots drink.\nLeaves breathe.',
      ));
      // The saved source opens, ready to study.
      expect(pressed(t, 'Start lesson'), isNotNull);
      expect(find.text('Saved to your Library.'), findsOneWidget);
      await tap(t, find.text('Library'));
      expect(find.text('Plant roots'), findsOneWidget);
      await tap(t, find.text('Paste text'));
      expect(value(t, 'Title'), isEmpty);
    });

    testWidgets('a failed save keeps the draft, and its key until it changes', (
      t,
    ) async {
      final library = await show(t);
      library.failure = const LibraryFailure(offline);
      await write(t, 'Roots', 'Roots drink.');
      await tap(t, key('Save to library'));
      expect(find.text(offline), findsOneWidget);
      await tap(t, key('Save to library'));
      expect(value(t, 'Text'), 'Roots drink.');
      await t.enterText(field('Text'), 'Roots drink a lot.');
      await tap(t, key('Save to library'));
      final keys = [for (final (_, key) in library.saves) key];
      expect(keys[1], keys[0]);
      expect(keys[2], isNot(keys[0]));
    });

    testWidgets('names each problem at its own field', (t) async {
      final library = await show(
        t,
        library: const Library(
          limits: (title: 5, text: 8, sources: 100, total: 4806),
        ),
      );
      await tap(t, find.text('Paste text'));
      await tap(t, key('Save to library'));
      expect(find.textContaining('Give it a title'), findsOneWidget);
      expect(find.textContaining('Paste some text'), findsOneWidget);
      expect(t.widget<TextField>(field('Title')).focusNode!.hasFocus, isTrue);
      // The limits count code points: five of these are ten UTF-16 units.
      await t.enterText(field('Title'), '🌳' * 5);
      await t.enterText(field('Text'), '🌳' * 9);
      await tap(t, key('Save to library'));
      expect(find.textContaining('Give it a title'), findsNothing);
      expect(
        find.textContaining('This text has 9 characters.'),
        findsOneWidget,
      );
      await t.enterText(field('Text'), '🌳' * 7);
      await tap(t, key('Save to library'));
      expect(find.textContaining('room for 6 more'), findsOneWidget);
      await t.enterText(field('Text'), '🌳' * 6);
      await tap(t, key('Save to library'));
      expect(library.saves, hasLength(1));
    });

    testWidgets('an unsaved draft is only discarded on request', (t) async {
      final library = await show(t);
      await write(t, 'Roots', 'Roots drink.');
      await systemBack(t);
      expect(find.text('Discard this text?'), findsOneWidget);
      await tap(t, find.text('Keep editing'));
      expect(value(t, 'Text'), 'Roots drink.');
      await tap(t, find.text('Library'));
      await tap(t, key('Discard'));
      expect(find.byType(BookPile), findsOneWidget);
      expect(library.exits, 0);
      await tap(t, find.text('Paste text'));
      expect(value(t, 'Text'), isEmpty);
      // An empty editor has nothing to ask about.
      await systemBack(t);
      expect(find.byType(BookPile), findsOneWidget);
    });

    testWidgets('losing the session drops the draft and the late save', (
      t,
    ) async {
      final library = await show(t);
      await write(t, 'Roots', 'Roots drink.');
      library.hold = Completer();
      pressed(t, 'Save to library')!();
      await t.pump();
      library.put(null);
      await t.pump();
      expect(find.byType(SourceText), findsNothing);
      library.failure = const LibraryFailure('Your session ended.');
      library.hold!.complete();
      await t.pumpAndSettle();
      expect(find.text('Your session ended.'), findsNothing);
      library.put([]);
      await t.pump();
      await tap(t, find.text('Paste text'));
      expect(value(t, 'Title'), isEmpty);
    });
  });

  group('adding files', () {
    SourceFile file(String name) => SourceFile(name: name, pages: const ['a']);
    ReadSource good(String name) =>
        () async => file(name);
    ReadSource bad(String reason) =>
        () async => throw LibraryFailure(reason);

    Future<void> choose(WidgetTester t, List<ReadSource> files) async {
      final library = t.state<LibraryState>(find.byType(Library));
      await t.tap(key('Add files'));
      await t.pump();
      library.picker!.complete(files);
      await t.pumpAndSettle();
    }

    testWidgets('keeps whole documents at once, without more steps', (t) async {
      final library = await show(t);
      final press = pressed(t, 'Add files')!;
      press();
      press();
      await t.pump();
      expect(library.picks, 1);
      final book = SourceFile(
        name: 'Forests.pdf',
        pages: [for (var i = 1; i <= 600; i++) '$i' * 3000],
        original: Uint8List(3),
      );
      library.picker!.complete([() async => book, good('soil.notes.md')]);
      await t.pumpAndSettle();
      expect(library.kept.map((k) => k.$1.title), ['Forests', 'soil.notes']);
      expect(library.kept.first.$1, same(book));
      expect(library.kept.first.$2, isNot(library.kept.last.$2));
      expect(find.text('Forests'), findsOneWidget);
      expect(find.text('2 files saved to your Library.'), findsOneWidget);
      expect(pressed(t, 'Add files'), isNotNull);
    });

    testWidgets('one that fails says so and does not hold up the rest', (
      t,
    ) async {
      final library = await show(t);
      await choose(t, [bad('a.pdf needs a password.'), good('b.pdf')]);
      expect(find.text('a.pdf needs a password.'), findsOneWidget);
      expect(library.kept.single.$1.name, 'b.pdf');
      library.failure = const LibraryFailure(offline);
      await choose(t, [good('c.pdf')]);
      expect(find.text('a.pdf needs a password.'), findsNothing);
      expect(find.text(offline), findsOneWidget);
    });

    testWidgets('nothing changes when it is cancelled', (t) async {
      final library = await show(t);
      await choose(t, const []);
      expect(library.kept, isEmpty);
      expect(pressed(t, 'Add files'), isNotNull);
    });

    testWidgets('dropped files wait for the shelf', (t) async {
      final library = await show(t, sources: (_) => null);
      library.drop([file('soil.pdf'), file('trees.pdf')]);
      await t.pump();
      expect(library.kept, isEmpty);
      library.put([]);
      await t.pumpAndSettle();
      expect(library.kept.map((k) => k.$1.name), ['soil.pdf', 'trees.pdf']);
    });

    testWidgets('a dropped file leaves a text being written alone', (t) async {
      final library = await show(t);
      await write(t, 'Roots', 'Roots drink.');
      library.drop([file('soil.pdf')]);
      await t.pumpAndSettle();
      expect(library.kept, hasLength(1));
      expect(value(t, 'Text'), 'Roots drink.');
    });

    testWidgets('a scan says that the tutor can look at it', (t) async {
      final library = await show(t, sources: (_) => [source('a', 'Scan', 0)]);
      await tap(t, find.text('Scan'));
      library.reads['a']!.complete('');
      await t.pumpAndSettle();
      expect(find.textContaining('Scanned pages.'), findsOneWidget);
      expect(find.textContaining('can still look at them'), findsOneWidget);
      expect(pressed(t, 'Start lesson'), isNotNull);
    });
  });

  group('choosing for a message', () {
    const picking = Library(adding: true);

    testWidgets('something saved is read, then added', (t) async {
      final library = await show(t, library: picking);
      await tap(t, find.text('Soil and water'));
      expect(pressed(t, 'Add to message'), isNull);
      library.reads['a']!.complete('Clay holds water.');
      await t.pumpAndSettle();
      expect(key('Start lesson'), findsNothing);
      expect(find.byType(TextField), findsNothing);
      await tap(t, key('Add to message'));
      expect(library.added, ['a']);
    });

    testWidgets('new files go straight to it', (t) async {
      final library = await show(t, library: picking);
      library.drop([
        const SourceFile(name: 'a.pdf', pages: ['a']),
        const SourceFile(name: 'b.pdf', pages: ['b']),
      ]);
      await t.pumpAndSettle();
      expect(library.added, ['kept1', 'kept2']);
    });

    testWidgets('pasting opens the editor, and back leads to the tutor', (
      t,
    ) async {
      final library = await show(t, library: picking);
      await tap(t, key('Paste text'));
      expect(field('Text'), findsOneWidget);
      await tap(t, find.text('Library'));
      expect(library.exits, 0);
      await tap(t, find.text('Tutor'));
      expect(library.exits, 1);
      await systemBack(t);
      expect(library.exits, 2);
    });

    testWidgets('a full library offers only what is saved', (t) async {
      await show(
        t,
        library: const Library(
          adding: true,
          limits: (title: 120, text: 40000, sources: 2, total: 1000000),
        ),
      );
      expect(pressed(t, 'Add files'), isNull);
      expect(pressed(t, 'Paste text'), isNull);
      expect(find.textContaining('up to 2 documents'), findsOneWidget);
      expect(find.text('Soil and water'), findsOneWidget);
    });

    testWidgets('fits a small phone at 200% text', (t) async {
      final handle = t.ensureSemantics();
      for (final dark in [false, true]) {
        await show(
          t,
          library: picking,
          size: const Size(320, 568),
          text: 2,
          dark: dark,
        );
        await t.pumpAndSettle();
        await expectLater(t, meetsGuideline(textContrastGuideline));
        await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
      }
      handle.dispose();
    });

    testWidgets('the screen enters the lesson materials:study made', (t) async {
      FlutterSecureStorage.setMockInitialValues({
        'flawlezz.session.https://example.test': 'session',
      });
      final writes = <(String, Map<String, dynamic>)>[];
      final entered = <ActiveLesson>[];
      var lost = true;
      final auth = Auth(
        MockClient((request) async {
          if (request.url.host == 'example.test') {
            return http.Response('{"token":"jwt"}', 200);
          }
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final path = body['path'] as String;
          if (request.url.path == '/api/mutation') {
            writes.add((path, body['args'] as Map<String, dynamic>));
            // The lesson is there, but the app never hears of it.
            if (lost) return http.Response('unavailable', 503);
          }
          return http.Response(
            jsonEncode({
              'status': 'success',
              'value': switch (path) {
                'materials:list' => {
                  'materials': [
                    {'id': 'a', 'title': 'Soil', 'chars': 5, 'createdAt': 0},
                  ],
                  'limits': {
                    'titleChars': 120,
                    'textChars': 40000,
                    'count': 100,
                    'totalChars': 1000000,
                  },
                },
                'materials:get' => {'id': 'a', 'text': 'Clay.'},
                'materials:study' => {'threadId': 'lesson'},
                _ => fail('Unexpected call $path'),
              },
            }),
            200,
          );
        }),
        site: Uri.https('example.test'),
        deployment: Uri.https('api.example.test'),
      );
      t.view
        ..physicalSize = const Size(1280, 900)
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final keys = <(String, String), String>{};
      Widget screen() => MaterialApp(
        theme: const Study(false).theme,
        home: LibraryScreen(
          auth: auth,
          launchKeys: keys,
          provider: 'anthropic',
          back: () {},
          enter: (lesson) async => entered.add(lesson),
          onExpired: () => fail('The session is valid.'),
        ),
      );
      await t.pumpWidget(screen());
      await t.pumpAndSettle();
      expect(key('Paste text'), findsOneWidget);
      await tap(t, find.text('Soil'));
      expect(writes, isEmpty);
      await tap(t, key('Start lesson'));
      final (path, args) = writes.single;
      expect(path, 'materials:study');
      expect(args, containsPair('id', 'a'));
      expect(args, containsPair('provider', 'anthropic'));
      expect(entered, isEmpty);
      // Trying again after leaving the Library is still the same request.
      lost = false;
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(screen());
      await t.pumpAndSettle();
      await tap(t, find.text('Soil'));
      await tap(t, key('Start lesson'));
      expect(writes.last.$2['launchKey'], args['launchKey']);
      expect(entered.single.threadId, 'lesson');
    });
  });

  for (final dark in [false, true]) {
    for (final (name, size, text) in [
      ('a small phone at 200% text', const Size(320, 568), 2.0),
      ('a phone with its keyboard up', const Size(360, 260), 1.0),
      ('a phone on its side', const Size(844, 390), 1.3),
    ]) {
      testWidgets('every step fits $name${dark ? ', dark' : ''}', (t) async {
        final handle = t.ensureSemantics();
        final library = await show(t, size: size, text: text, dark: dark);
        await expectLater(t, meetsGuideline(textContrastGuideline));
        await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
        await write(t, 'Photosynthesis in the lowlands', 'word ' * 4000);
        await tap(t, find.text('Library'));
        await expectLater(t, meetsGuideline(textContrastGuideline));
        await tap(t, find.text('Keep editing'));
        await tap(t, key('Save to library'));
        await tap(t, find.byTooltip('Delete document'));
        await expectLater(t, meetsGuideline(textContrastGuideline));
        await tap(t, key('Delete document'));
        expect(library.deletes, ['new']);
        handle.dispose();
      });
    }
  }
}
