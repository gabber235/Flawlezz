import 'dart:io';

import 'package:flawlezz_widgetbook/main.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:visual_kit/visual_kit.dart';
import 'package:widgetbook/widgetbook.dart';

Iterable<(String, WidgetbookUseCase)> _useCases(List<WidgetbookNode> nodes, [String path = '']) sync* {
  for (final n in nodes) {
    if (n is WidgetbookUseCase) yield ('$path/${n.name}', n);
    if (n is WidgetbookComponent) yield* _useCases(n.useCases, '$path/${n.name}');
    if (n is WidgetbookCategory) yield* _useCases(n.children ?? const [], '$path/${n.name}');
  }
}

void main() {
  setUpAll(() async {
    Future<void> load(String family, List<String> files) async {
      final loader = FontLoader(family);
      for (final f in files) {
        loader.addFont(Future.value(ByteData.sublistView(File('../packages/visual_kit/fonts/$f').readAsBytesSync())));
      }
      await loader.load();
    }

    await load('packages/visual_kit/Fredoka', ['Fredoka-Medium.ttf', 'Fredoka-SemiBold.ttf']);
    await load('packages/visual_kit/Lexend', ['Lexend-Regular.ttf', 'Lexend-Medium.ttf']);
  });

  final cases = _useCases(catalogue()).toList();

  test('the catalogue lists both scenes and every kit part', () {
    final paths = cases.map((c) => c.$1).toList();
    for (final part in ['TCP slow start', 'Projectile motion', 'Stage', 'Step bar', 'Grabbable', 'Turn sideways prompt', 'Layout check']) {
      expect(paths.any((p) => p.contains('/$part/')), isTrue, reason: '$part is missing');
    }
  });

  // Every use case builds and runs for a second in both themes and every viewport.
  for (final (path, useCase) in cases) {
    for (final palette in [StagePalette.night, StagePalette.day]) {
      for (final size in [desktop, phoneSideways, phoneUpright]) {
        testWidgets('$path, ${palette.light.name}, ${size.name}', (tester) async {
          tester.view
            ..physicalSize = size.size
            ..devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            WidgetsApp(
              color: const Color(0xFF000000),
              builder: (context, _) => StageTheme(palette: palette, child: Builder(builder: useCase.builder)),
            ),
          );
          await tester.pump(const Duration(milliseconds: 500));
          await tester.pump(const Duration(milliseconds: 500));
        });
      }
    }
  }
}
