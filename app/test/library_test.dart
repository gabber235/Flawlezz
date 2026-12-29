import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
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
    this.attach = false,
    this.ask,
    this.adding = false,
    this.showing = true,
  });
  final bool showing;
  final bool attach, adding;
  final TextEditingController? ask;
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
  final shown = <Uint8List>[];
  Completer<SourceFile?>? picker;
  Completer<void>? hold;
  LibraryFailure? failure;
  int exits = 0, retries = 0, picks = 0;

  Future<SourceFile> Function()? dropped;

  void put(List<SavedSource>? next) => setState(() => sources = next);
  void drop(SourceFile file) => setState(() => dropped = () async => file);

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
    attach: widget.attach,
    ask: widget.ask,
    dropped: dropped,
    showPage: widget.showing ? shown.add : null,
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
    delete: (source) async {
      deletes.add(source.id);
      await reach();
      put([
        for (final row in sources!)
          if (row.id != source.id) row,
      ]);
    },
    add: widget.adding ? (source) => added.add(source.id) : null,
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
    await tap(t, find.text('Add text'));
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
      await tap(t, find.text('Add text'));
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
      expect(pressed(t, 'Add text'), isNull);
      expect(find.textContaining('up to 2 texts'), findsOneWidget);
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

    testWidgets('starts with what was written to the tutor', (t) async {
      final draft = TextEditingController(text: 'Explain the last part');
      addTearDown(draft.dispose);
      final library = await show(t, library: Library(attach: true, ask: draft));
      await tap(t, find.text('Soil and water'));
      library.reads['a']!.complete('Clay holds water.');
      await t.pumpAndSettle();
      expect(find.text('Explain the last part'), findsOneWidget);
      await t.enterText(field(label), 'Explain clay');
      expect(draft.text, 'Explain clay');
      await tap(t, key('Start lesson'));
      expect(library.lessons.single.$3, 'Explain clay');
    });
  });

  group('deleting', () {
    testWidgets('says what stays behind, and only then deletes', (t) async {
      final library = await open(t);
      await tap(t, find.text('Delete text'));
      expect(find.textContaining('some or all of the text'), findsOneWidget);
      expect(library.deletes, isEmpty);
      await tap(t, find.text('Keep it'));
      expect(key('Start lesson'), findsOneWidget);
      await tap(t, find.text('Delete text'));
      final press = pressed(t, 'Delete text')!;
      press();
      press();
      await t.pumpAndSettle();
      expect(library.deletes, ['a']);
      expect(find.text('Soil and water'), findsNothing);
      expect(find.text('Tree species'), findsOneWidget);
      expect(find.text('Deleted from your library.'), findsOneWidget);
    });

    testWidgets('a failure keeps the source and the question', (t) async {
      final library = await open(t);
      library.failure = const LibraryFailure(offline);
      await tap(t, find.text('Delete text'));
      await tap(t, key('Delete text'));
      expect(find.text(offline), findsOneWidget);
      expect(find.byType(SourceText), findsOneWidget);
      library.failure = null;
      await tap(t, key('Delete text'));
      expect(library.deletes, ['a', 'a']);
      expect(find.byType(BookPile), findsOneWidget);
    });

    testWidgets('the book leaves the pile once', (t) async {
      await open(t, still: false);
      await tap(t, find.text('Delete text'));
      await t.tap(key('Delete text'));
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
    testWidgets('goes through review to an explicit save', (t) async {
      final library = await show(t);
      await write(
        t,
        '  Plant   roots ',
        '\n\u0007Roots drink.\r\nLeaves breathe. ',
      );
      await tap(t, key('Check text'));
      expect(library.saves, isEmpty);
      expect(
        t.widget<SourceText>(find.byType(SourceText)).text,
        'Roots drink.\nLeaves breathe.',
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
      expect(find.text('Saved to your library.'), findsOneWidget);
      await tap(t, find.text('Library'));
      expect(find.text('Plant roots'), findsOneWidget);
      await tap(t, find.text('Add text'));
      expect(value(t, 'Title'), isEmpty);
    });

    testWidgets('a failed save keeps the draft, and its key until it changes', (
      t,
    ) async {
      final library = await show(t);
      library.failure = const LibraryFailure(offline);
      await write(t, 'Roots', 'Roots drink.');
      await tap(t, key('Check text'));
      await tap(t, key('Save to library'));
      expect(find.text(offline), findsOneWidget);
      await tap(t, key('Save to library'));
      await tap(t, find.widgetWithText(TextButton, 'Edit').last);
      expect(value(t, 'Text'), 'Roots drink.');
      await t.enterText(field('Text'), 'Roots drink a lot.');
      await tap(t, key('Check text'));
      await tap(t, key('Save to library'));
      final keys = [for (final (_, key) in library.saves) key];
      expect(keys[1], keys[0]);
      expect(keys[2], isNot(keys[0]));
    });

    testWidgets('names each problem at its own field', (t) async {
      await show(
        t,
        library: const Library(
          limits: (title: 5, text: 8, sources: 100, total: 4806),
        ),
      );
      await tap(t, find.text('Add text'));
      await tap(t, key('Check text'));
      expect(find.textContaining('Give it a title'), findsOneWidget);
      expect(find.textContaining('Paste some text'), findsOneWidget);
      expect(t.widget<TextField>(field('Title')).focusNode!.hasFocus, isTrue);
      // The limits count code points: five of these are ten UTF-16 units.
      await t.enterText(field('Title'), '🌳' * 5);
      await t.enterText(field('Text'), '🌳' * 9);
      await tap(t, key('Check text'));
      expect(find.textContaining('Give it a title'), findsNothing);
      expect(find.textContaining('This has 9 characters.'), findsOneWidget);
      await t.enterText(field('Text'), '🌳' * 7);
      await tap(t, key('Check text'));
      expect(find.textContaining('room for 6 more'), findsOneWidget);
      await t.enterText(field('Text'), '🌳' * 6);
      await tap(t, key('Check text'));
      expect(find.byType(SourceText), findsOneWidget);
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
      await tap(t, find.text('Add text'));
      expect(value(t, 'Text'), isEmpty);
      // An empty editor has nothing to ask about.
      await systemBack(t);
      expect(find.byType(BookPile), findsOneWidget);
    });

    testWidgets('a draft handed over opens for review when it is complete', (
      t,
    ) async {
      await show(
        t,
        library: const Library(draft: (title: 'Roots', text: 'Roots drink.')),
      );
      expect(key('Save to library'), findsOneWidget);
    });

    testWidgets('losing the session drops the draft and the late save', (
      t,
    ) async {
      final library = await show(t);
      await write(t, 'Roots', 'Roots drink.');
      await tap(t, key('Check text'));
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
      await tap(t, find.text('Add text'));
      expect(value(t, 'Title'), isEmpty);
    });
  });

  group('choosing a file', () {
    Future<LibraryState> editor(WidgetTester t) async {
      final library = await show(t);
      await tap(t, find.text('Add text'));
      return library;
    }

    Future<void> give(WidgetTester t, LibraryState library, SourceFile? file) {
      library.picker!.complete(file);
      return t.pumpAndSettle();
    }

    testWidgets('a long document lets the learner choose pages that fit', (
      t,
    ) async {
      final library = await editor(t);
      await t.tap(find.text('Choose a file'));
      await t.pump();
      await give(
        t,
        library,
        SourceFile.paged(
          name: 'Forests.pdf',
          pages: [for (var i = 1; i <= 6; i++) '$i' * 15000],
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Use pages 1 to 2'), findsOneWidget);
      final later = find.byTooltip('Move last page forward one page');
      await t.ensureVisible(later);
      await t.tap(later);
      await t.pump();
      // The start follows, so the choice always fits.
      expect(find.text('Use pages 2 to 3'), findsOneWidget);
      final use = find.text('Use pages 2 to 3');
      await t.ensureVisible(use);
      await t.tap(use);
      await t.pumpAndSettle();
      expect(find.text('Forests, pages 2 to 3'), findsOneWidget);
      expect(find.textContaining('## Page 2'), findsOneWidget);
      expect(find.textContaining('## Page 4'), findsNothing);
    });

    testWidgets('a long presentation offers slides, a long text its parts', (
      t,
    ) async {
      final library = await editor(t);
      final long = [for (var i = 1; i <= 6; i++) '$i' * 15000];
      await tap(t, key('Choose a file'));
      await give(
        t,
        library,
        SourceFile.paged(
          name: 'Forests.pptx',
          pages: long,
          unit: DocumentUnit.slide,
        ),
      );
      expect(find.text('Choose slides'), findsOneWidget);
      await tap(t, key('Use slides 1 to 2'));
      expect(find.text('Forests, slides 1 to 2'), findsOneWidget);
      expect(find.textContaining('## Slide 2'), findsOneWidget);
      await tap(t, find.text('Edit').last);
      await tap(t, key('Choose a file'));
      await give(
        t,
        library,
        SourceFile.paged(
          name: 'Forests.docx',
          pages: long,
          unit: DocumentUnit.part,
        ),
      );
      expect(find.text('Choose parts'), findsOneWidget);
      await tap(t, key('Use parts 1 to 2'));
      expect(
        find.textContaining('The text from Forests, parts 1 to 2.docx'),
        findsOneWidget,
      );
      await tap(t, key('Replace text'));
      expect(find.textContaining('## Part'), findsNothing);
    });

    testWidgets('pages of a long document ask before they replace text', (
      t,
    ) async {
      final library = await editor(t);
      await t.enterText(field('Text'), 'My words.');
      await tap(t, key('Choose a file'));
      await give(
        t,
        library,
        SourceFile.paged(
          name: 'Forests.pdf',
          pages: [for (var i = 1; i <= 6; i++) '$i' * 15000],
        ),
      );
      await tap(t, key('Use pages 1 to 2'));
      expect(find.text('Replace your text?'), findsOneWidget);
      await tap(t, find.text('Keep my text'));
      await tap(t, find.text('Back to editing'));
      expect(value(t, 'Text'), 'My words.');
      await tap(t, key('Choose a file'));
      await give(
        t,
        library,
        SourceFile.paged(
          name: 'Forests.pdf',
          pages: [for (var i = 1; i <= 6; i++) '$i' * 15000],
        ),
      );
      await tap(t, key('Use pages 1 to 2'));
      await tap(t, key('Replace text'));
      expect(find.text('Forests, pages 1 to 2'), findsOneWidget);
    });

    testWidgets('counts exactly what the chosen pages hold', (t) async {
      final library = await editor(t);
      await tap(t, key('Choose a file'));
      final file = SourceFile.paged(
        name: 'Forests.pdf',
        pages: ['', 'a' * 9000, '', '🌲' * 9000, 'b' * 30000],
      );
      await give(t, library, file);
      expect(find.text('Use pages 2 to 4'), findsOneWidget);
      final length = file.between(1, 3).runes.length;
      expect(length, 18024);
      expect(find.text('18,024 of 40,000 characters'), findsOneWidget);
    });

    testWidgets('opens one dialog and goes to review', (t) async {
      final library = await editor(t);
      final press = pressed(t, 'Choose a file')!;
      press();
      press();
      await t.pump();
      expect(library.picks, 1);
      expect(pressed(t, 'Check text'), isNull);
      await give(
        t,
        library,
        SourceFile(name: 'soil.notes.md', text: 'Clay.\r\nSand.'),
      );
      expect(find.text('soil.notes'), findsOneWidget);
      expect(
        t.widget<SourceText>(find.byType(SourceText)).text,
        'Clay.\nSand.',
      );
      expect(library.saves, isEmpty);
    });

    testWidgets('nothing changes when it is cancelled', (t) async {
      final library = await editor(t);
      await tap(t, key('Choose a file'));
      await give(t, library, null);
      expect(value(t, 'Title'), isEmpty);
      expect(pressed(t, 'Choose a file'), isNotNull);
    });

    testWidgets('asks before it replaces text, and keeps a typed title', (
      t,
    ) async {
      final library = await editor(t);
      await t.enterText(field('Title'), 'Mine');
      await t.enterText(field('Text'), 'My words.');
      await tap(t, key('Choose a file'));
      await give(t, library, SourceFile(name: 'soil.md', text: 'Clay.'));
      expect(find.textContaining('soil.md takes the place'), findsOneWidget);
      await tap(t, find.text('Keep my text'));
      expect(value(t, 'Text'), 'My words.');
      await tap(t, key('Choose a file'));
      await give(t, library, SourceFile(name: 'soil.md', text: 'Clay.'));
      await tap(t, key('Replace text'));
      expect(find.text('Mine'), findsOneWidget);
      expect(t.widget<SourceText>(find.byType(SourceText)).text, 'Clay.');
    });

    testWidgets('a file that cannot be used leaves the draft alone', (t) async {
      final library = await editor(t);
      await t.enterText(field('Text'), 'My words.');
      await tap(t, key('Choose a file'));
      await give(t, library, SourceFile(name: 'blank.txt', text: ' \n'));
      expect(find.textContaining('blank.txt is empty.'), findsOneWidget);
      await tap(t, key('Choose a file'));
      await give(t, library, SourceFile(name: 'book.txt', text: 'a' * 40001));
      expect(
        find.textContaining('book.txt has 40,001 characters.'),
        findsOneWidget,
      );
      await tap(t, key('Choose a file'));
      library.picker!.completeError(
        const LibraryFailure('Choose a plain text or Markdown file.'),
      );
      await t.pumpAndSettle();
      expect(
        find.text('Choose a plain text or Markdown file.'),
        findsOneWidget,
      );
      expect(value(t, 'Text'), 'My words.');
    });

    group('a page as a picture', () {
      late List<int> drawn;
      late Map<int, Completer<Uint8List>> waiting;
      final paper = img.encodeJpg(img.Image(width: 20, height: 28));

      SourceFile document(List<String> pages) => SourceFile.paged(
        name: 'lecture.pdf',
        pages: pages,
        picture: (page) {
          drawn.add(page);
          return waiting[page]?.future ?? Future.value(paper);
        },
      );
      setUp(() {
        drawn = [];
        waiting = {};
      });

      testWidgets('a scan opens on its pages, and one goes along', (t) async {
        final library = await editor(t);
        await t.tap(find.text('Choose a file'));
        await t.pump();
        await give(t, library, document(List.filled(9, '')));
        expect(find.text('Choose one page'), findsOneWidget);
        expect(find.textContaining('no selectable text'), findsOneWidget);
        await tap(t, find.byTooltip('Next page'));
        await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await t.pumpAndSettle();
        expect(find.text('Page 3 of 9'), findsOneWidget);
        await tap(t, key('Add page 3 to message'));
        expect(library.shown, [paper]);
        expect(library.saves, isEmpty);
        await tap(t, find.text('Back to editing'));
        expect(find.text('Choose a file'), findsOneWidget);
      });

      testWidgets('only the page they stop at is drawn', (t) async {
        final library = await editor(t);
        await t.tap(find.text('Choose a file'));
        await t.pump();
        waiting[0] = Completer();
        await give(t, library, document(List.filled(9, '')));
        expect(pressed(t, 'Add page 1 to message'), isNull);
        for (var i = 0; i < 5; i++) {
          await t.tap(find.byTooltip('Next page'));
          await t.pump();
        }
        waiting[0]!.complete(paper);
        await t.pumpAndSettle();
        expect(drawn, [0, 5]);
        expect(pressed(t, 'Add page 6 to message'), isNotNull);
      });

      testWidgets('a page that fails says so, and another still works', (
        t,
      ) async {
        final library = await editor(t);
        await t.tap(find.text('Choose a file'));
        await t.pump();
        waiting[0] = Completer();
        await give(t, library, document(['', '']));
        waiting[0]!.completeError(const FormatException());
        await t.pumpAndSettle();
        expect(find.textContaining('Can’t show this page'), findsOneWidget);
        expect(pressed(t, 'Add page 1 to message'), isNull);
        await tap(t, find.byTooltip('Next page'));
        expect(pressed(t, 'Add page 2 to message'), isNotNull);
      });

      testWidgets('text offers its pages until the learner edits it', (
        t,
      ) async {
        final library = await editor(t);
        await t.tap(find.text('Choose a file'));
        await t.pump();
        await give(t, library, document(['Clay.', 'Sand.']));
        await tap(t, find.text('Use a page as a picture'));
        expect(find.text('Page 1 of 2'), findsOneWidget);
        await t.sendKeyEvent(LogicalKeyboardKey.escape);
        await t.pumpAndSettle();
        await tap(t, find.text('Edit').last);
        await t.enterText(field('Text'), 'My own words.');
        await tap(t, key('Check text'));
        expect(find.text('Use a page as a picture'), findsNothing);
      });

      testWidgets('a title of their own is not lost to a picture', (t) async {
        final library = await editor(t);
        await t.tap(find.text('Choose a file'));
        await t.pump();
        await give(t, library, document(['Clay.']));
        await tap(t, find.text('Edit').last);
        await t.enterText(field('Title'), 'Week 3');
        await tap(t, key('Check text'));
        expect(find.text('Use a page as a picture'), findsNothing);
      });

      testWidgets('a scan never takes the place of typed words', (t) async {
        final library = await editor(t);
        await t.enterText(field('Text'), 'My own words.');
        await t.pump();
        await tap(t, find.text('Choose a file'));
        await give(t, library, document(['', '']));
        expect(find.textContaining('find any text'), findsOneWidget);
        expect(value(t, 'Text'), 'My own words.');
      });
    });

    testWidgets('a dropped file waits for the shelf and is then reviewed', (
      t,
    ) async {
      final library = await show(t, sources: (_) => null);
      library.drop(SourceFile(name: 'soil.md', text: 'Clay.'));
      await t.pump();
      library.put([source('a', 'Soil and water')]);
      await t.pumpAndSettle();
      expect(t.widget<SourceText>(find.byType(SourceText)).text, 'Clay.');
      // Another one over the review asks before it replaces the first.
      library.drop(SourceFile(name: 'trees.md', text: 'Oak.'));
      await t.pumpAndSettle();
      expect(value(t, 'Text'), 'Clay.');
      expect(find.textContaining('trees.md'), findsWidgets);
      expect(library.saves, isEmpty);
    });

    testWidgets('a question about a book survives a dropped file', (t) async {
      final library = await open(t);
      await t.enterText(find.byType(TextField), 'Why does clay swell?');
      library.drop(SourceFile(name: 'empty.md', text: ''));
      await t.pumpAndSettle();
      expect(find.textContaining('empty.md is empty'), findsOneWidget);
      await tap(t, find.text('Tree species'));
      expect(find.text('Why does clay swell?'), findsNothing);
      await tap(t, find.text('Library'));
      await tap(t, find.text('Soil and water'));
      expect(find.text('Why does clay swell?'), findsOneWidget);
    });

    testWidgets('a full library takes no dropped file', (t) async {
      final library = await show(
        t,
        library: const Library(
          attach: true,
          limits: (title: 120, text: 40000, sources: 2, total: 1000000),
        ),
      );
      library.drop(SourceFile(name: 'soil.md', text: 'Clay.'));
      await t.pumpAndSettle();
      expect(find.textContaining('Your Library is full'), findsOneWidget);
      expect(find.byType(SourceText), findsNothing);
    });

    testWidgets('a file that arrives after leaving is ignored', (t) async {
      final library = await editor(t);
      await tap(t, key('Choose a file'));
      await tap(t, find.text('Library'));
      await tap(t, find.text('Add text'));
      expect(pressed(t, 'Choosing…'), isNull);
      await give(t, library, SourceFile(name: 'soil.md', text: 'Clay.'));
      expect(value(t, 'Text'), isEmpty);
      expect(pressed(t, 'Choose a file'), isNotNull);
    });
  });

  testWidgets('during a lesson a text is read, then added to the message', (
    t,
  ) async {
    final library = await show(
      t,
      library: const Library(attach: true, adding: true),
    );
    await tap(t, find.text('Soil and water'));
    expect(pressed(t, 'Add to message'), isNull);
    library.reads['a']!.complete('Clay holds water.');
    await t.pumpAndSettle();
    expect(key('Start lesson'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    await tap(t, key('Add to message'));
    expect(library.added, ['a']);
  });

  group('attaching from the tutor', () {
    const attach = Library(attach: true);

    testWidgets('a chosen file is reviewed, saved and started one step at a '
        'time', (t) async {
      final library = await show(t, library: attach);
      expect(find.text('Add text'), findsNothing);
      final press = pressed(t, 'Choose a file')!;
      press();
      press();
      await t.pump();
      expect(library.picks, 1);
      library.picker!.complete(SourceFile(name: 'soil.md', text: 'Clay.'));
      await t.pumpAndSettle();
      expect(t.widget<SourceText>(find.byType(SourceText)).text, 'Clay.');
      expect(library.saves, isEmpty);
      await tap(t, key('Save to library'));
      expect(library.saves.single.$1, (title: 'soil', text: 'Clay.'));
      expect(library.lessons, isEmpty);
      await tap(t, key('Start lesson'));
      expect(library.lessons.single.$1, 'new');
    });

    testWidgets('pasting opens the editor, and back leads to the tutor', (
      t,
    ) async {
      final library = await show(t, library: attach);
      await tap(t, key('Paste text'));
      expect(field('Text'), findsOneWidget);
      await tap(t, find.text('Library'));
      expect(library.exits, 0);
      await tap(t, find.text('Tutor'));
      expect(library.exits, 1);
      await systemBack(t);
      expect(library.exits, 2);
    });

    testWidgets('saved material is read before its lesson is confirmed', (
      t,
    ) async {
      final library = await show(t, library: attach);
      await tap(t, find.text('Soil and water'));
      library.reads['a']!.complete('Clay holds water.');
      await t.pumpAndSettle();
      expect(library.lessons, isEmpty);
      await tap(t, key('Start lesson'));
      expect(library.lessons.single.$1, 'a');
    });

    testWidgets('a cancelled or unusable file stays on the picker', (t) async {
      final library = await show(t, library: attach);
      await tap(t, key('Choose a file'));
      library.picker!.complete(null);
      await t.pumpAndSettle();
      expect(find.byType(BookPile), findsOneWidget);
      await tap(t, key('Choose a file'));
      library.picker!.complete(SourceFile(name: 'blank.txt', text: ' '));
      await t.pumpAndSettle();
      expect(find.textContaining('blank.txt is empty.'), findsOneWidget);
      // The problem belongs to the file, not to the next material.
      await tap(t, find.text('Soil and water'));
      expect(find.textContaining('blank.txt is empty.'), findsNothing);
    });

    testWidgets('a file without a usable title opens in the editor', (t) async {
      final library = await show(t, library: attach);
      await tap(t, key('Choose a file'));
      library.picker!.complete(SourceFile(name: '.md', text: 'Clay.'));
      await t.pumpAndSettle();
      expect(find.textContaining('Give it a title'), findsOneWidget);
      expect(value(t, 'Text'), 'Clay.');
      expect(t.widget<TextField>(field('Title')).focusNode!.hasFocus, isTrue);
    });

    testWidgets('a full library offers only what is saved', (t) async {
      await show(
        t,
        library: const Library(
          attach: true,
          limits: (title: 120, text: 40000, sources: 2, total: 1000000),
        ),
      );
      expect(pressed(t, 'Choose a file'), isNull);
      expect(pressed(t, 'Paste text'), isNull);
      expect(find.textContaining('up to 2 texts'), findsOneWidget);
      expect(find.text('Soil and water'), findsOneWidget);
    });

    testWidgets('fits a small phone at 200% text', (t) async {
      final handle = t.ensureSemantics();
      for (final dark in [false, true]) {
        await show(
          t,
          library: attach,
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
          attach: true,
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
        await tap(t, key('Check text'));
        await expectLater(t, meetsGuideline(textContrastGuideline));
        await tap(t, key('Save to library'));
        await tap(t, find.byTooltip('Delete text'));
        await expectLater(t, meetsGuideline(textContrastGuideline));
        await tap(t, key('Delete text'));
        expect(library.deletes, ['new']);
        handle.dispose();
      });
    }
  }
}
