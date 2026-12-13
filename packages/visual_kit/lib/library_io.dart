/// Reads a visual library from disk, for tools and tests. The app gets its
/// entries from the backend.
library;

import 'dart:convert';
import 'dart:io';

import 'src/library/entry.dart';

/// Reads every `*.json` entry in [dir]. Throws a [FormatException] naming
/// the file of the first bad entry.
Library loadLibrary(String dir) {
  final d = Directory(dir);
  if (!d.existsSync()) return Library.empty;
  final files =
      d
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  return Library([
    for (final f in files)
      () {
        try {
          return LibraryEntry.fromJson(
            (jsonDecode(f.readAsStringSync()) as Map).cast<String, Object?>(),
          );
        } on FormatException catch (e) {
          throw FormatException('${f.path}: ${e.message}');
        }
      }(),
  ]);
}
