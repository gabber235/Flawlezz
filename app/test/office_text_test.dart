import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learner/library.dart';
import 'package:learner_ui/library.dart';

const _names =
    'xmlns:w="w" xmlns:r="r" xmlns:a="a" xmlns:p="p" xmlns:m="m" xmlns:mc="mc" '
    'xmlns:dgm="dgm"';

String _relations(Map<String, (String, String)> all) =>
    '<Relationships>${[for (final MapEntry(:key, value: (type, target)) in all.entries) '<Relationship Id="$key" Type="http://any/$type" Target="$target"/>'].join()}</Relationships>';

XFile _file(String name, Map<String, String> parts) {
  final zip = Archive();
  for (final MapEntry(:key, :value) in parts.entries) {
    zip.addFile(ArchiveFile.bytes(key, utf8.encode(value)));
  }
  final bytes = ZipEncoder().encodeBytes(zip);
  return XFile.fromData(bytes, name: name, path: name);
}

/// A Word file with [body].
XFile word(String body, {String styles = '', String numbering = ''}) => _file(
  'Soil.docx',
  {
    '_rels/.rels': _relations({'a': ('officeDocument', '/word/document.xml')}),
    'word/_rels/document.xml.rels': _relations({
      'a': ('styles', 'styles.xml'),
      'b': ('numbering', 'numbering.xml'),
    }),
    'word/styles.xml': '<w:styles $_names>$styles</w:styles>',
    'word/numbering.xml': '<w:numbering $_names>$numbering</w:numbering>',
    'word/document.xml':
        '<w:document $_names><w:body>$body</w:body></w:document>',
  },
);

String par(String text, {String look = ''}) =>
    '<w:p><w:pPr>$look</w:pPr><w:r><w:t>$text</w:t></w:r></w:p>';

String item(String text, int list, [int level = 0]) => par(
  text,
  look: '<w:numPr><w:ilvl w:val="$level"/><w:numId w:val="$list"/></w:numPr>',
);

/// A presentation with the content of each slide.
XFile slides(
  List<String> shapes, {
  Map<String, String> more = const {},
}) => _file('Soil.PPTX', {
  '_rels/.rels': _relations({'a': ('officeDocument', 'ppt/presentation.xml')}),
  // The order of the presentation is not that of the file names.
  'ppt/presentation.xml':
      '<p:presentation $_names><p:sldIdLst>${[for (var i = shapes.length; i > 0; i--) '<p:sldId id="25$i" r:id="s$i"/>'].join()}</p:sldIdLst></p:presentation>',
  'ppt/_rels/presentation.xml.rels': _relations({
    for (var i = 1; i <= shapes.length; i++)
      's$i': ('slide', 'slides/slide$i.xml'),
  }),
  for (final (i, content) in shapes.indexed)
    'ppt/slides/slide${shapes.length - i}.xml':
        '<p:sld $_names><p:cSld><p:spTree>'
        '$content</p:spTree></p:cSld></p:sld>',
  ...more,
});

String shape(List<String> paragraphs, {String? place}) =>
    '<p:sp><p:nvSpPr><p:nvPr>${place == null ? '' : '<p:ph type="$place"/>'}'
    '</p:nvPr></p:nvSpPr><p:txBody>${paragraphs.join()}</p:txBody></p:sp>';

String line(String text, {String look = ''}) =>
    '<a:p>$look<a:r><a:t>$text</a:t></a:r></a:p>';

void main() {
  test('a Word file keeps its headings, lists and tables', () async {
    final source = await readSource(
      word(
        [
          par('Bodem', look: '<w:pStyle w:val="Kop1"/>'),
          par('Bodem 3', look: '<w:pStyle w:val="Inhopg1"/>'),
          par('Soil holds water &amp; air.'),
          item('Name a clay.', 1),
          item('Its color', 1, 1),
          item('Its weight', 1, 1),
          item('Name a sand.', 1),
          item('Its color', 1, 1),
          item('Wet', 2),
          '<w:tbl><w:tr><w:tc>${par('Clay')}</w:tc><w:tc>${par('heavy')}'
              '</w:tc></w:tr><w:tr><w:tc>${par('Sand')}</w:tc>'
              '<w:tc>${par('light')}</w:tc></w:tr></w:tbl>',
        ].join(),
        // The names of styles are English in every language of Word.
        styles:
            '<w:style w:styleId="Kop1"><w:name w:val="heading 1"/></w:style>'
            '<w:style w:styleId="Inhopg1"><w:name w:val="toc 1"/></w:style>',
        numbering:
            '<w:abstractNum w:abstractNumId="0">'
            '<w:lvl w:ilvl="0"><w:start w:val="3"/>'
            '<w:numFmt w:val="decimal"/></w:lvl>'
            '<w:lvl w:ilvl="1"><w:numFmt w:val="lowerLetter"/></w:lvl>'
            '</w:abstractNum>'
            '<w:abstractNum w:abstractNumId="1"><w:lvl w:ilvl="0">'
            '<w:numFmt w:val="bullet"/></w:lvl></w:abstractNum>'
            '<w:num w:numId="1"><w:abstractNumId w:val="0"/></w:num>'
            '<w:num w:numId="2"><w:abstractNumId w:val="1"/></w:num>',
      ),
    );
    expect(source.text, '''
# Bodem

Soil holds water & air.

3. Name a clay.
  a. Its color
  b. Its weight
4. Name a sand.
  a. Its color
- Wet
Clay | heavy
Sand | light''');
  });

  test('raised numbers and formulas keep their meaning', () async {
    String run(String text, [String look = '']) =>
        '<w:r><w:rPr>$look</w:rPr><w:t>$text</w:t></w:r>';
    const raised = '<w:vertAlign w:val="superscript"/>';
    String m(String text) => '<m:r><m:t>$text</m:t></m:r>';
    final source = await readSource(
      word(
        '<w:p>${run('10')}${run('-', raised)}${run('6', raised)}'
        '${run(' on the 1')}${run('st', raised)}${run(' day')}'
        '${run('secret', '<w:vanish/>')}</w:p>'
        '<w:p><m:oMath><m:f><m:num>${m('a+b')}</m:num><m:den>${m('2')}'
        '</m:den></m:f>${m('=')}<m:sSup><m:e>${m('x')}</m:e><m:sup>'
        '${m('n+1')}</m:sup></m:sSup>${m('+')}<m:rad><m:deg/><m:e>'
        '${m('y')}</m:e></m:rad></m:oMath></w:p>',
      ),
    );
    expect(source.text, '10^-6 on the 1st day\n\n(a+b)/2=x^(n+1)+√(y)');
  });

  test('removed words and copies for older versions stay out', () async {
    final source = await readSource(
      word(
        '<w:p><w:r><w:t>Kept.</w:t></w:r>'
        '<w:moveFrom><w:r><w:t>Moved.</w:t></w:r></w:moveFrom>'
        '<w:r><mc:AlternateContent><mc:Choice><w:txbxContent>'
        '${par('In a box.')}</w:txbxContent></mc:Choice><mc:Fallback>'
        '<w:txbxContent>${par('In a box.')}</w:txbxContent></mc:Fallback>'
        '</mc:AlternateContent></w:r></w:p>',
      ),
    );
    expect(source.text, 'Kept.\n\nIn a box.');
  });

  test('a long Word file splits at headings without losing a word', () async {
    const heading = '<w:outlineLvl w:val="0"/>';
    final source = await readSource(
      word(
        [
          for (var i = 1; i <= 4; i++)
            par('Chapter $i', look: heading) + par('$i' * 3000),
        ].join(),
      ),
    );
    expect(source.pages.map((part) => part.split('\n').first), [
      for (var i = 1; i <= 4; i++) '# Chapter $i',
    ]);
    // A part is not something of the document, so it leaves no mark.
    expect(
      source.text,
      [
        for (var i = 1; i <= 4; i++) '# Chapter $i\n\n${'$i' * 3000}',
      ].join('\n\n'),
    );
  });

  test('slides come in order, with bullets, tables and notes', () async {
    final source = await readSource(
      slides(
        [
          shape([line('A body')], place: 'body') +
              shape([line('Soil')], place: 'title') +
              shape([line('1')], place: 'sldNum'),
          '<p:pic/>',
          [
            shape([
              line('Clay'),
              line('holds water', look: '<a:pPr lvl="1"/>'),
            ], place: 'body'),
            '<p:graphicFrame><a:tbl><a:tr><a:tc>${line('Sand')}</a:tc>'
                '<a:tc>${line('dry')}</a:tc></a:tr></a:tbl>'
                '</p:graphicFrame>',
          ].join(),
        ],
        more: {
          'ppt/slides/_rels/slide3.xml.rels': _relations({
            'n': ('notesSlide', '../notesSlides/notesSlide1.xml'),
          }),
          'ppt/notesSlides/notesSlide1.xml':
              '<p:notes $_names>${shape([line('Say why.')], place: 'body')}'
              '${shape([line('1')], place: 'sldNum')}</p:notes>',
        },
      ),
    );
    expect(source.pages, [
      'Soil\n\nA body\n\nSpeaker notes:\n\nSay why.',
      '',
      '- Clay\n  - holds water\nSand | dry',
    ]);
    expect(source.text, startsWith('## Slide 1\n\nSoil'));
    expect(source.text, contains('## Slide 3\n\n- Clay'));
  });

  test('says what to do with a file it cannot read', () async {
    Future<void> refuses(XFile file, String reason) => expectLater(
      readSource(file),
      throwsA(
        isA<LibraryFailure>().having((f) => f.message, 'message', reason),
      ),
    );
    XFile raw(String name) => XFile.fromData(
      Uint8List.fromList([0xd0, 0xcf]),
      name: name,
      path: name,
    );
    const damaged =
        'Can’t open this file. It may be damaged or need a password. Try saving a new copy without a password.';
    await refuses(raw('a.docx'), damaged);
    await refuses(raw('a.pptx'), damaged);
    await refuses(_file('a.docx', {'word/other.xml': '<a/>'}), damaged);
    const empty =
        'No text found in this file. The Library can’t read text in pictures.';
    await refuses(word('<w:p/>'), empty);
    await refuses(slides(['<p:pic/>']), empty);
    const older =
        'This file uses an older format. Save Word files as .docx and PowerPoint files as .pptx. Then choose the new file.';
    expect(isSource(raw('a.DOC')), isTrue);
    await refuses(raw('a.DOC'), older);
    await refuses(raw('a.ppt'), older);
  });
}
