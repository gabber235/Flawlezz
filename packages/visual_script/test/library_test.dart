import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:visual_kit/board.dart' as b;
import 'package:visual_kit/library_io.dart';
import 'package:visual_script/src/search.dart';
import 'package:visual_script/visual_script.dart';

void main() {
  final library = loadLibrary('library/entries');

  test('the library has entries and each passes its self check', () {
    expect(library.entries, isNotEmpty);
    for (final e in library.entries.values) {
      final board = Script.compile(e.example).board(library: library);
      expect(board.check(), isEmpty, reason: e.id);
    }
  });

  test('every entry file is named by its id', () {
    for (final f in Directory('library/entries').listSync().whereType<File>()) {
      final id = (jsonDecode(f.readAsStringSync()) as Map)['id'];
      expect(f.uri.pathSegments.last, '$id.json');
    }
  });

  test('a subject the library lacks is reported, not drawn blank', () {
    final board = b.Board(
      b.Visual(title: 'x', steps: ['a']),
      (f) => b.Scene(
        caption: 'x',
        parts: [
          b.Diagram(things: [b.Subject('s', 'no-such-subject')]),
        ],
      ),
      library: library,
    );
    expect(board.check().join(), contains('no subject "no-such-subject"'));
  });

  test('search finds an entry by its words and says when nothing fits', () {
    final index = LibraryIndex([
      for (final f in Directory('library/entries').listSync().whereType<File>())
        SearchDoc.fromJson(
          (jsonDecode(f.readAsStringSync()) as Map).cast<String, Object?>(),
        ),
      SearchDoc(
        id: 'volcano',
        kind: 'subject',
        title: 'Volcano',
        description: 'A cutaway volcano with a magma chamber.',
        tags: ['volcano', 'eruption', 'magma', 'geology'],
        usage: "Subject('v', 'volcano')",
      ),
    ]);
    expect(
      index.search('hot air balloons rising').first.doc.id,
      'hot-air-balloon',
    );
    expect(index.search('magma eruption').first.doc.id, 'volcano');
    expect(index.answer('sonnet rhyme scheme'), startsWith('Nothing'));
  });
}
