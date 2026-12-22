// Renders every library entry's example, light and dark, into
// library/renders/ (not in git). Renders are derived from the entries, so
// they are made on demand: after a checkout, or by the checker when an
// entry joins.
//
// Run from packages/visual_script:
//   flutter test eval/library_render_test.dart

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:visual_kit/library_io.dart';
import 'package:visual_kit/visual_kit.dart';

import 'harness.dart';

void main() {
  final library = loadLibrary('library/entries');
  Directory('library/renders').createSync(recursive: true);
  for (final e in library.entries.values) {
    testWidgets(e.id, (tester) async {
      final a = await tryVisual(
        tester,
        Answer(e.example, 0, 'library', 0),
        library: library,
      );
      final board = a.board;
      if (board == null) fail('${e.id}: ${a.errors.join('; ')}');
      for (final (t, p) in [
        ('night', StagePalette.night),
        ('day', StagePalette.day),
      ]) {
        final full = '${Directory.systemTemp.path}/${e.id}-$t.png';
        await renderBoard(tester, board, full, p, board.stepCount - 1);
        await tester.runAsync(
          () => Process.run('magick', [
            full,
            '-resize',
            '640x400',
            'library/renders/${e.id}-$t.png',
          ]),
        );
      }
      tester.view.reset();
    });
  }
}
