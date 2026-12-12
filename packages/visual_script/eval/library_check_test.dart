// Checks candidate library entries before they join the library: the entry
// must parse, its example visual must compile, pass the self check and the
// layout check at every step, and its light and dark renders must score at
// least LIB_MIN with the look judge. Passing entries are written to
// library/entries with their renders and check results.
//
// Run from packages/visual_script:
//   flutter test eval/library_check_test.dart
// Settings (environment):
//   LIB_DIR    candidate folder (default library/candidates)
//   LIB_ONLY   comma separated ids
//   LIB_MIN    lowest look score that joins (default 50)
//   LIB_JUDGE  0 to skip the judge (nothing joins then)

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:visual_kit/board.dart' as b;
import 'package:visual_kit/library_io.dart';
import 'package:visual_kit/visual_kit.dart';

import 'harness.dart';
import 'judge.dart';

final _env = Platform.environment;
final _dir = _env['LIB_DIR'] ?? 'library/candidates';
final _min = int.parse(_env['LIB_MIN'] ?? '50');
final _judge = _env['LIB_JUDGE'] != '0';
final _only = (_env['LIB_ONLY'] ?? '')
    .split(',')
    .where((s) => s.isNotEmpty)
    .toSet();

class _Check {
  _Check(this.id, this.raw);
  final String id;
  final Map<String, Object?> raw;
  b.LibraryEntry? entry;
  final errors = <String>[];
  LookScore? look;
  bool get rendered => File('$_dir/$id-night.png').existsSync();
}

void main() {
  final files =
      Directory(_dir)
          .listSync()
          .whereType<File>()
          .where(
            (f) => RegExp(r'/[a-z0-9-]+\.json$').hasMatch(f.path),
          )
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  final checks = <_Check>[];

  for (final f in files) {
    final id = f.uri.pathSegments.last.replaceAll('.json', '');
    if (_only.isNotEmpty && !_only.contains(id)) continue;
    testWidgets(id, timeout: const Timeout(Duration(minutes: 4)), (
      tester,
    ) async {
      final raw = (jsonDecode(f.readAsStringSync()) as Map)
          .cast<String, Object?>();
      final c = _Check(id, raw);
      checks.add(c);
      for (final t in ['night', 'day']) {
        final png = File('$_dir/$id-$t.png');
        if (png.existsSync()) png.deleteSync();
      }
      try {
        c.entry = b.LibraryEntry.fromJson(raw);
      } on FormatException catch (e) {
        c.errors.add('The entry does not parse: ${e.message}');
        return;
      }
      if (c.entry!.id != id) {
        c.errors.add('"id" is "${c.entry!.id}" but the file is $id.json.');
      }
      // The library as it is, plus this entry (a layout's example may use
      // subjects already in the library).
      final library = b.Library([
        ...loadLibrary('library/entries').entries.values.where(
          (e) => e.id != id,
        ),
        c.entry!,
      ]);
      final a = await tryVisual(
        tester,
        Answer(c.entry!.example, 0, 'library', 0),
        library: library,
      );
      c.errors.addAll(a.errors.map((e) => 'Example: $e'));
      final board = a.board;
      if (board == null) return;
      for (final (t, p) in [
        ('night', StagePalette.night),
        ('day', StagePalette.day),
      ]) {
        await renderBoard(
          tester,
          board,
          '$_dir/$id-$t.png',
          p,
          board.stepCount - 1,
        );
      }
      tester.view.reset();
    });
  }

  tearDownAll(() async {
    // Judge four at a time, after every render.
    if (_judge) {
      final todo = checks
          .where((c) => c.errors.isEmpty && c.rendered)
          .toList();
      for (var i = 0; i < todo.length; i += 4) {
        await Future.wait([
          for (final c in todo.skip(i).take(4))
            judgeLook(
              ['$_dir/${c.id}-night.png', '$_dir/${c.id}-day.png'],
              'A library entry, "${c.entry!.title}": ${c.entry!.description} '
              'Shown in its example scene; judge how good this subject or '
              'layout looks and whether a learner would recognise it.',
            ).then((l) => c.look = l),
        ]);
      }
    }
    Directory('library/entries').createSync(recursive: true);
    Directory('library/renders').createSync(recursive: true);
    final lines = <String>[];
    for (final c in checks) {
      final look = c.look?.total;
      final joins = c.errors.isEmpty && look != null && look >= _min;
      File('$_dir/${c.id}.check.json').writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert({
          'id': c.id,
          'joins': joins,
          'errors': c.errors,
          if (c.look != null) 'look': c.look!.toJson(),
        }),
      );
      lines.add(
        '${joins ? 'JOIN' : 'FAIL'} ${c.id} look ${look ?? '-'} '
        '${c.errors.isEmpty ? c.look?.note ?? '' : c.errors.first}',
      );
      if (!joins) continue;
      for (final t in ['night', 'day']) {
        // Small renders for browsing and search results.
        await Process.run('magick', [
          '$_dir/${c.id}-$t.png',
          '-resize',
          '640x400',
          'library/renders/${c.id}-$t.png',
        ]);
      }
      final out = {
        ...c.raw,
        'renders': {
          'night': 'renders/${c.id}-night.png',
          'day': 'renders/${c.id}-day.png',
        },
        'checks': {
          'look': look,
          'scores': c.look!.scores,
          'note': c.look!.note,
          'layout': 'pass',
          'date': DateTime.now().toIso8601String().substring(0, 10),
        },
      };
      File(
        'library/entries/${c.id}.json',
      ).writeAsStringSync(const JsonEncoder.withIndent(' ').convert(out));
    }
    File('$_dir/check.log').writeAsStringSync('${lines.join('\n')}\n');
    // ignore: avoid_print
    print(lines.join('\n'));
  });
}
