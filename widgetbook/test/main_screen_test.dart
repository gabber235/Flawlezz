// The main screen design directions render in both themes on a phone and a
// desktop without overflow. With SHOT_DIR set, each render is also written
// there as a PNG for review.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flawlezz_widgetbook/main.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:visual_kit/visual_kit.dart';

import 'fonts.dart';

void main() {
  setUpAll(loadCatalogueFonts);
  final shots = Platform.environment['SHOT_DIR'];

  test('there are three main screen directions', () {
    expect(mainScreenDirections, hasLength(3));
  });

  for (final (name, screen) in mainScreenDirections) {
    for (final palette in [StagePalette.night, StagePalette.day]) {
      for (final size in [phoneUpright, desktop]) {
        final mode = palette.isNight ? 'dark' : 'light';
        testWidgets('$name, $mode, ${size.name}', (tester) async {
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
                child: RepaintBoundary(key: key, child: screen),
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
            final slug = name.toLowerCase().replaceAll(RegExp('[^a-z]+'), '-');
            final file = File(
              '$shots/${slug.replaceAll(RegExp('^-|-\$'), '')}'
              '-$mode-${size.name.toLowerCase().replaceAll(' ', '-')}.png',
            );
            await file.writeAsBytes(png!.buffer.asUint8List());
          });
        });
      }
    }
  }
}
