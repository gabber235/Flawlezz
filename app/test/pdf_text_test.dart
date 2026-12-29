import 'dart:convert';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as jpeg;
import 'package:learner/library.dart';
import 'package:learner/pdf_text.dart';
import 'package:learner_ui/library.dart';

/// A small real PDF with one line of Helvetica per entry of each page.
Uint8List pdf(List<List<String>> pages) {
  final out = StringBuffer('%PDF-1.4\n');
  final offsets = <int>[];
  void object(String body) {
    offsets.add(out.length);
    out.write('${offsets.length} 0 obj\n$body\nendobj\n');
  }

  final kids = [for (var i = 0; i < pages.length; i++) '${4 + i * 2} 0 R'];
  object('<< /Type /Catalog /Pages 2 0 R >>');
  object('<< /Type /Pages /Kids [${kids.join(' ')}] /Count ${pages.length} >>');
  object('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>');
  for (final (i, lines) in pages.indexed) {
    object(
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] '
      '/Resources << /Font << /F1 3 0 R >> >> /Contents ${5 + i * 2} 0 R >>',
    );
    final content =
        'BT /F1 12 Tf 14 TL 72 720 Td '
        '${[for (final line in lines) '($line) Tj T*'].join(' ')} ET';
    object('<< /Length ${content.length} >>\nstream\n$content\nendstream');
  }
  final start = out.length;
  out.write('xref\n0 ${offsets.length + 1}\n0000000000 65535 f \n');
  for (final offset in offsets) {
    out.write('${'$offset'.padLeft(10, '0')} 00000 n \n');
  }
  out.write(
    'trailer << /Size ${offsets.length + 1} /Root 1 0 R >>\n'
    'startxref\n$start\n%%EOF\n',
  );
  return ascii.encode(out.toString());
}

void main() {
  XFile file(Uint8List bytes, [String name = 'lecture.pdf']) =>
      XFile.fromData(bytes, name: name, path: name);

  test('a PDF becomes numbered pages of text', () async {
    final source = await readSource(
      file(
        pdf([
          ['Shadows and light'],
          [],
          ['Similar triangles'],
        ]),
      ),
    );
    expect(source.name, 'lecture.pdf');
    expect(source.pages, ['Shadows and light', '', 'Similar triangles']);
    expect(
      source.text,
      '## Page 1\n\nShadows and light\n\n## Page 3\n\nSimilar triangles',
    );
  });

  test('a page can be drawn as it looks', () async {
    final source = await readSource(
      file(
        pdf([
          [],
          ['Shadows and light'],
        ]),
      ),
    );
    final [blank, written] = [
      for (var i = 0; i < 2; i++) jpeg.decodeJpg(await source.picture!(i))!,
    ];
    expect((written.width, written.height), (1212, 1568));
    // White paper, with ink only on the page that has words.
    int darkest(jpeg.Image page) => page.fold(
      255,
      (least, pixel) => pixel.g < least ? pixel.g.toInt() : least,
    );
    expect(darkest(blank), greaterThan(250));
    expect(darkest(written), lessThan(90));
    await expectLater(source.picture!(9), throwsA(PdfFailure.damaged));
  });

  test('a scan has empty pages, and a damaged file says what to do', () async {
    Matcher says(String words) => throwsA(
      isA<LibraryFailure>().having(
        (e) => e.message,
        'message',
        contains(words),
      ),
    );
    expect((await readSource(file(pdf([[], []])))).pages, ['', '']);
    await expectLater(
      readSource(file(ascii.encode('%PDF-1.4 nothing else'))),
      says('couldn’t be opened'),
    );
  });

  test('two reads at once both finish', () async {
    final both = await Future.wait([
      for (final words in ['One', 'Two'])
        pdfPages(
          pdf([
            for (var i = 0; i < 40; i++) ['$words $i'],
          ]),
        ),
    ]);
    expect(both.map((pages) => pages[7]), ['One 7', 'Two 7']);
  });

  test('page layout does not leak into the text', () {
    expect(
      tidyPages([
        for (var i = 1; i <= 5; i++)
          'Biology 101\r\nOsmosis moves water across a mem\u0002\r\nbrane '
              'toward the side with more\r\nsolute.\r\nA new thought\r\n$i / 5',
      ]).first,
      'Osmosis moves water across a membrane toward the side with more solute.\n'
      'A new thought',
    );
    // One very long row says nothing about how wide the text runs.
    expect(
      tidyPages([
        'Water crosses the membrane toward\nthe side that holds more solute and\n'
            'stops when both sides balance out.\n${'0.1 ' * 15}',
      ]).first,
      startsWith(
        'Water crosses the membrane toward the side that holds more solute and '
        'stops when both sides balance out.\n0.1',
      ),
    );
    // A number that is content, not a page number, keeps its line.
    expect(
      tidyPages([
        for (final dose in [5, 10, 20, 40]) 'Dose: $dose mg\nGroup $dose',
      ]).last,
      'Dose: 40 mg\nGroup 40',
    );
    // One numbered exercise on each page is not a page number.
    const words = ['clay', 'sand', 'silt', 'peat'];
    for (final heading in ['Exercise', 'Practice question', 'Opgave']) {
      expect(
        tidyPages([
          for (final (i, word) in words.indexed)
            '$heading ${i + 1}\nWhy $word?\nHow $word?',
        ]).last,
        '$heading 4\nWhy peat?\nHow peat?',
      );
    }
    for (final footer in [
      'Page #',
      'Soil · #',
      '# of 4',
      'Soil, page #',
      '#',
    ]) {
      expect(
        tidyPages([
          for (final (i, word) in words.indexed)
            'Why $word?\nHow $word?\n${footer.replaceAll('#', '${i + 1}')}',
        ]).last,
        'Why peat?\nHow peat?',
        reason: footer,
      );
    }
    expect(tidyPages(['sodium chloride\npotassium nitrate']), [
      'sodium chloride\npotassium nitrate',
    ]);
    // Too few pages to tell a header from the text.
    expect(tidyPages(['Same\nA', 'Same\nB']), ['Same\nA', 'Same\nB']);
  });
}
