// Every frame of every lesson concept and every screen renders in both themes on a phone held
// upright, a phone held sideways and a desktop, without overflow. With
// SHOT_DIR set, each render is also written there as a PNG for review.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flawlezz_widgetbook/main.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:visual_kit/test_fonts.dart';
import 'package:visual_kit/visual_kit.dart';

/// The kit's stage fonts and the concepts' own, from disk.
Future<void> _loadFonts() async {
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await icons.load();
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final entry in manifest) {
    final family = entry['family'] as String;
    if (!family.startsWith('packages/flutter_math_fork/')) continue;
    final loader = FontLoader(family);
    for (final font in entry['fonts'] as List) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
  await loadStageFonts('../packages/visual_kit/fonts');
  for (final family in [
    'BricolageGrotesque',
    'AtkinsonHyperlegibleNext',
    'ShantellSans',
  ]) {
    final loader = FontLoader('packages/learner_ui/$family')
      ..addFont(
        Future.value(
          ByteData.sublistView(
            File('../app/ui/fonts/$family.ttf').readAsBytesSync(),
          ),
        ),
      );
    await loader.load();
  }
}

String _slug(String s) => s
    .toLowerCase()
    .replaceAll(RegExp('[^a-z0-9]+'), '-')
    .replaceAll(RegExp(r'^-|-$'), '');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadFonts);
  final shots = Platform.environment['SHOT_DIR'];

  test('three concepts on one moment, and three on a whole lesson', () {
    expect(lessonConcepts, hasLength(3));
    expect(stateConcepts, hasLength(3));
    expect(Beat.values, hasLength(5));
    expect(Turn.values, hasLength(5));
  });

  // Every frame, by concept: its name and how to build it.
  final frames = <(String, String, Widget Function())>[
    for (final concept in lessonConcepts)
      for (final beat in Beat.values)
        (concept.name, beatNames[beat]!, () => concept.frame(beat)),
    for (final concept in stateConcepts)
      for (final turn in Turn.values)
        (concept.name, turnNames[turn]!, () => concept.frame(turn)),
    for (final screen in screens)
      for (final (name, build) in screen.frames) (screen.name, name, build),
  ];

  for (final (concept, frame, build) in frames) {
    for (final palette in [StagePalette.night, StagePalette.day]) {
      for (final size in [desktop, phoneSideways, phoneUpright]) {
        final mode = palette.isNight ? 'dark' : 'light';
        testWidgets('$concept, $frame, $mode, ${size.name}', (tester) async {
          tester.view
            ..physicalSize = size.size * 2
            ..devicePixelRatio = 2;
          addTearDown(tester.view.reset);
          final key = GlobalKey();
          await tester.pumpWidget(
            WidgetsApp(
              color: const Color(0xFF000000),
              builder: (context, _) => StageTheme(
                palette: palette,
                child: RepaintBoundary(key: key, child: build()),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 600));
          await tester.pump(const Duration(milliseconds: 600));
          expect(tester.takeException(), isNull);
          Future<void> capture(String name) async {
            if (shots == null) return;
            final boundary =
                key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            await tester.runAsync(() async {
              final image = await boundary.toImage(pixelRatio: 2);
              try {
                final png = await image.toByteData(
                  format: ui.ImageByteFormat.png,
                );
                await File(
                  '$shots/${_slug(concept)}-${_slug(name)}'
                  '-${_slug(size.name)}-$mode.png',
                ).writeAsBytes(png!.buffer.asUint8List());
              } finally {
                image.dispose();
              }
            });
          }

          await capture(frame);
          if (concept == 'Lesson workbench' && frame == 'network') {
            // Fixed times keep the idle bird and packet reproducible.
            Future<void> tap(String button) async {
              await tester.tap(find.text(button));
              await tester.pump();
            }

            await tap('Show me');
            await tester.pump(const Duration(milliseconds: 520));
            await capture('sending');
            await tester.pump(const Duration(seconds: 4));
            if (find.text('Actions').evaluate().isNotEmpty) {
              await tester.tap(find.text('Actions'));
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 450));
            }
            await tester.tap(find.text('Duplicate'));
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 750));
            await tester.pump();
            final start = tester.getCenter(
              find.byKey(const Key('socket Laptop 1')),
            );
            final end = tester.getCenter(
              find.byKey(const Key('socket Database -1')),
            );
            await tester.dragFrom(start, end - start);
            await tester.pump();
            await tap('Send');
            await tester.pump(const Duration(seconds: 2));
            await tap('Wrap up');
            await tester.pump(const Duration(milliseconds: 850));
            await tester.pump();
            expect(
              find.text('The round trip went from 4 hops to 2.'),
              findsOneWidget,
            );
            await capture('comparison');
          }
          if (concept == 'Typed lesson' && frame == 'ready') {
            await tester.tap(find.text('Notebook'));
            await tester.pumpAndSettle();
            expect(find.text('In this lesson'), findsOneWidget);
            await capture('notebook');
          }
        });
      }
    }
  }
}
