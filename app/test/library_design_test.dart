import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learner_ui/lesson_key.dart';
import 'package:learner_ui/library.dart';
import 'package:learner_ui/library_books.dart';
import 'package:learner_ui/study.dart';
import 'package:material_ui/material_ui.dart';

/// Pass a folder to also write each state there as a picture.
const shots = String.fromEnvironment('LIBRARY_SHOTS');

SavedSource book(String id, String title, int characters) => (
  id: id,
  title: title,
  characters: characters,
  addedAt: DateTime(2026, 12, 3),
);

final books = [
  book('a', 'Soil and water', 5200),
  book('b', 'Tree species of the lowlands', 24000),
  book('c', 'How cells turn light into sugar', 12000),
  book('d', 'Latin verbs', 1800),
];

void main() {
  final frame = GlobalKey();

  setUpAll(() async {
    if (shots.isEmpty) return;
    for (final (family, file) in [
      ('BricolageGrotesque', 'BricolageGrotesque'),
      ('AtkinsonHyperlegibleNext', 'AtkinsonHyperlegibleNext'),
    ]) {
      final font = Directory('ui/fonts')
          .listSync(recursive: true)
          .whereType<File>()
          .firstWhere(
            (entry) => entry.path.contains(file) && entry.path.endsWith('.ttf'),
          );
      final bytes = ByteData.sublistView(font.readAsBytesSync());
      await (FontLoader(
        'packages/learner_ui/$family',
      )..addFont(Future.value(bytes))).load();
    }
    final icons = await rootBundle.load('fonts/MaterialIcons-Regular.otf');
    await (FontLoader('MaterialIcons')..addFont(Future.value(icons))).load();
  });

  Future<void> show(
    WidgetTester t, {
    List<SavedSource>? sources,
    String? error,
    SavedSource? open,
    SourceDraft? draft,
    Size size = const Size(1280, 860),
    bool dark = true,
    bool still = false,
  }) async {
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      RepaintBoundary(
        key: frame,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: Study(dark).theme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: still),
            child: child!,
          ),
          home: LibraryStage(
            key: UniqueKey(),
            sources: sources,
            error: error,
            open: open,
            draft: draft,
            payment: 'Free trial',
            back: () {},
            retry: () {},
            read: (_) async =>
                '# Clay\n\nClay holds water because its grains are tiny.\n\n'
                '## Sand\n\n${'Water runs through sand quickly. ' * 14}',
            pick: () async => const [],
            keep: (file, _) async => book('new', file.title, 900),
            save: (draft, _) async => book('new', draft.title, 900),
            delete: (_) async {},
            study: (_, _, _) async {},
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> shoot(WidgetTester t, String name) async {
    if (shots.isEmpty) return;
    final boundary =
        frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await t.runAsync(() async {
      final image = await boundary.toImage();
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('$shots/$name.png').writeAsBytes(png!.buffer.asUint8List());
      image.dispose();
    });
  }

  for (final (width, size) in [
    ('wide', const Size(1280, 860)),
    ('phone', const Size(390, 844)),
  ]) {
    for (final dark in [true, false]) {
      final look = '$width ${dark ? 'dark' : 'light'}';
      testWidgets('every state settles and fits, $look', (t) async {
        Future<void> state(
          String name, {
          List<SavedSource>? sources,
          String? error,
          SavedSource? open,
          SourceDraft? draft,
        }) async {
          await show(
            t,
            sources: sources,
            error: error,
            open: open,
            draft: draft,
            size: size,
            dark: dark,
          );
          expect(t.takeException(), isNull, reason: name);
          await shoot(t, '$name $look'.replaceAll(' ', '-'));
        }

        await state('shelf', sources: books);
        await state('empty', sources: []);
        await state('loading');
        await state('failed', error: 'Couldn’t reach Flawlezz.');
        await state('detail', sources: books, open: books[1]);
        await t.enterText(
          find.byType(TextField),
          'Explain why clay swells, and what that does to a foundation. '
          'I have an exam question about it.',
        );
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        await shoot(t, 'asking $look'.replaceAll(' ', '-'));
        await state('scan', sources: books, open: book('e', 'Lab notes', 0));
        await state(
          'paste',
          sources: books,
          draft: (title: 'Soil', text: 'Clay holds water.'),
        );
      });
    }
  }

  testWidgets('loading is announced and books take its place', (t) async {
    final handle = t.ensureSemantics();
    await show(t);
    expect(find.bySemanticsLabel('Loading'), findsOneWidget);
    expect(find.byType(LessonKey), findsNothing);
    await show(t, sources: books);
    expect(find.byType(WaitingShelf), findsNothing);
    expect(find.byType(BookPile), findsOneWidget);
    handle.dispose();
  });

  testWidgets('a hovered book comes forward', (t) async {
    await show(t, sources: books);
    final title = find.text('Latin verbs');
    final before = t.getTopLeft(title).dx;
    final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(t.getCenter(title));
    await t.pumpAndSettle();
    expect(t.getTopLeft(title).dx, lessThan(before));
    await shoot(t, 'hover');
  });

  testWidgets('reduced motion shows the finished page at once', (t) async {
    await show(t, sources: books, still: true);
    expect(t.binding.hasScheduledFrame, isFalse);
    // No timer wakes the constellation later either.
    await t.pump(const Duration(seconds: 20));
    expect(t.binding.hasScheduledFrame, isFalse);
  });
}
