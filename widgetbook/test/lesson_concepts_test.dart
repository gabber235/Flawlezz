// Every frame of every lesson concept and every screen renders in both themes on a phone held
// upright, a phone held sideways and a desktop, without overflow. With
// SHOT_DIR set, each render is also written there as a PNG for review.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flawlezz_widgetbook/lesson_concepts/typed_demo.dart';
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
  await loadStageFonts('../packages/visual_kit/fonts');
  for (final family in [
    'BricolageGrotesque',
    'AtkinsonHyperlegibleNext',
    'ShantellSans',
  ]) {
    final loader = FontLoader(family)
      ..addFont(
        Future.value(
          ByteData.sublistView(File('fonts/$family.ttf').readAsBytesSync()),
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
    ('Typed', 'Probe', () => const TypedDemo()),
    ('Typed', 'Interrupted', () => const TypedDemo(interrupt: true)),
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
          if (shots == null) return;
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          await tester.runAsync(() async {
            final image = await boundary.toImage(pixelRatio: 2);
            final png = await image.toByteData(format: ui.ImageByteFormat.png);
            await File(
              '$shots/${_slug(concept)}-${_slug(frame)}'
              '-${_slug(size.name)}-$mode.png',
            ).writeAsBytes(png!.buffer.asUint8List());
          });
        });
      }
    }
  }
}
