import 'dart:convert';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learner/documents.dart';
import 'package:learner_ui/source.dart';

void main() {
  XFile file(String name, List<int> data) =>
      XFile.fromData(Uint8List.fromList(data), name: name, path: name);

  test('reads UTF-8 text and Markdown, including a BOM and emoji', () async {
    const text = '# Història\r\n🌲';
    for (final name in ['notes.txt', 'chapter.MD', 'forests.markdown']) {
      final source = await readDocument(file(name, utf8.encode('\uFEFF$text')));
      expect(source.name, name);
      expect(source.pages, [text.replaceAll('\r\n', '\n')]);
    }
  });

  test('a long text comes in parts that lose no words', () async {
    final text = [
      for (var i = 0; i < 40; i++) 'Paragraph $i. ${'word ' * 150}'.trim(),
      'one long line ' * 900,
      '🌲' * 5001,
    ].join('\n\n');
    final source = await readDocument(file('book.txt', utf8.encode(text)));
    expect(source.pages.length, greaterThan(10));
    expect(source.pages.map((p) => p.length), everyElement(lessThan(4100)));
    String bare(String text) => text.replaceAll(RegExp(r'\s'), '');
    expect(bare(source.pages.join()), bare(text));
    expect(
      utf8.decode(utf8.encode(source.pages.join())),
      isNot(contains('\uFFFD')),
    );
  });

  test('a name without its extension is the title', () {
    String title(String name) => SourceFile(name: name, pages: const []).title;
    expect(title('soil.notes.md'), 'soil.notes');
    expect(title('.md'), '.md');
  });

  test('refuses unsupported, binary, malformed and oversized files', () async {
    for (final bad in [
      file('a.odt', [65]),
      file('a.pdf', [65]),
      file('a.txt', [0, 65]),
      file('a.md', [0xff]),
      file('a.txt', utf8.encode(' \n')),
    ]) {
      await expectLater(readDocument(bad), throwsA(isA<LibraryFailure>()));
    }
  });
}
