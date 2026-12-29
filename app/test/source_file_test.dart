import 'dart:convert';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learner/library.dart';
import 'package:learner_ui/library.dart';

void main() {
  XFile file(String name, List<int> data) =>
      XFile.fromData(Uint8List.fromList(data), name: name, path: name);

  test('reads UTF-8 text and Markdown, including a BOM and emoji', () async {
    const text = '# Història\r\n🌲';
    for (final name in ['notes.txt', 'chapter.MD', 'forests.markdown']) {
      final source = await readSource(file(name, utf8.encode('\uFEFF$text')));
      expect((source.name, source.text), (name, text));
    }
  });

  test('refuses unsupported, binary, malformed and oversized files', () async {
    for (final bad in [
      file('a.docx', [65]),
      file('a.pdf', [65]),
      file('a.txt', [0, 65]),
      file('a.md', [0xff]),
      file('a.txt', Uint8List(1024 * 1024 + 1)),
    ]) {
      await expectLater(readSource(bad), throwsA(isA<LibraryFailure>()));
    }
  });
}
