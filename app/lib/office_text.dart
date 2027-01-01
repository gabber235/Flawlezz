import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

/// A Word or PowerPoint file that can't be opened. One with a password is not
/// a zip file, just like a damaged one, so the two can't be told apart.
class OfficeFailure implements Exception {
  const OfficeFailure();
}

/// The text of a Word file, read on this device. It comes in parts of a few
/// thousand characters that start at a heading where they can. Word itself
/// only knows its pages while it shows them.
Future<List<String>> wordParts(Uint8List bytes) =>
    Isolate.run(() => _read(bytes, (file) => _Word(file).parts()));

/// The text of every slide with its speaker notes, in the order of the
/// presentation. A slide of only pictures is empty.
Future<List<String>> slideTexts(Uint8List bytes) =>
    Isolate.run(() => _read(bytes, _slides));

/// Plain text in parts of a few thousand characters, cut between paragraphs
/// where it can be.
List<String> plainParts(String text) {
  const most = 4000;
  final parts = <String>[];
  var part = '';
  void end() {
    if (part.trim().isNotEmpty) parts.add(part.trim());
    part = '';
  }

  final paragraphs = text
      .replaceAll(RegExp(r'\r\n?'), '\n')
      .split(RegExp(r'\n[ \t]*\n'));
  for (final paragraph in paragraphs) {
    if (part.length + paragraph.length > most) end();
    var rest = paragraph;
    while (rest.length > most) {
      final space = rest.lastIndexOf(RegExp(r'\s'), most);
      // Without a space it is cut anywhere but within one character.
      var at = space > 0 ? space : most;
      if (space <= 0 && (rest.codeUnitAt(at) & 0xfc00) == 0xdc00) at--;
      parts.add(rest.substring(0, at).trim());
      rest = rest.substring(at);
    }
    part = part.isEmpty ? rest : '$part\n\n$rest';
  }
  end();
  return parts;
}

T _read<T>(Uint8List bytes, T Function(_Package) read) {
  try {
    return read(_Package(bytes));
  } catch (_) {
    // The file can break any assumption, also in ways that are an Error.
    throw const OfficeFailure();
  }
}

/// The zip file around the documents, which name each other by relation.
class _Package {
  _Package(Uint8List bytes) : _zip = ZipDecoder().decodeBytes(bytes);
  final Archive _zip;

  /// How much text may still be unpacked. A small file can hold far more than
  /// fits in memory.
  int _room = 60 * 1024 * 1024;

  XmlElement? read(String? path) {
    final file = path == null ? null : _zip.findFile(path);
    if (file == null) return null;
    // The size it claims is checked before it unpacks, the real one after.
    if (file.size > _room) throw const OfficeFailure();
    final bytes = file.readBytes()!;
    if ((_room -= bytes.length) < 0) throw const OfficeFailure();
    return XmlDocument.parse(_decoded(bytes)).rootElement;
  }

  static String _decoded(Uint8List bytes) {
    final little = bytes.length > 1 && bytes[0] == 0xff && bytes[1] == 0xfe;
    final big = bytes.length > 1 && bytes[0] == 0xfe && bytes[1] == 0xff;
    if (!little && !big) return utf8.decode(bytes);
    final data = ByteData.sublistView(bytes);
    return String.fromCharCodes([
      for (var i = 2; i + 1 < bytes.length; i += 2)
        data.getUint16(i, little ? Endian.little : Endian.big),
    ]);
  }

  /// What [path] refers to.
  List<({String id, String type, String path})> relations(String path) {
    final cut = path.lastIndexOf('/') + 1;
    final folder = path.substring(0, cut);
    final root = read('${folder}_rels/${path.substring(cut)}.rels');
    return [
      for (final relation in root?.childElements ?? const <XmlElement>[])
        if (relation.attr('TargetMode') != 'External')
          (
            id: relation.attr('Id') ?? '',
            type: (relation.attr('Type') ?? '').split('/').last,
            path: Uri.parse(
              '/$folder',
            ).resolve(relation.attr('Target') ?? '').path.substring(1),
          ),
    ];
  }

  /// The document that the whole file is about.
  String get main =>
      relations('').firstWhere((r) => r.type == 'officeDocument').path;
}

extension on XmlElement {
  String get kind => name.local;

  /// Names are compared without their namespace, which differs between the two
  /// variants of the standard.
  String? attr(String name) =>
      attributes.where((a) => a.name.local == name).firstOrNull?.value;

  XmlElement? child(String kind) =>
      childElements.where((e) => e.kind == kind).firstOrNull;

  Iterable<XmlElement> all(String kind) =>
      descendantElements.where((e) => e.kind == kind);

  /// Whether a switch such as "bold" is set.
  bool on(String kind) => switch (child(kind)) {
    null => false,
    final set => !const {'0', 'false', 'off'}.contains(set.attr('val')),
  };
}

/// The words of one paragraph, where raised text and formulas keep their
/// meaning: ten to the sixth must not turn into 106.
class _Line {
  final _out = StringBuffer(), _raised = StringBuffer();

  void add(String text, {bool raised = false}) {
    if (raised) {
      _raised.write(text);
    } else {
      _lower();
      _out.write(text);
    }
  }

  void _lower() {
    final text = _raised.toString();
    _raised.clear();
    // An ordinal such as 1st is raised for looks only.
    _out.write(
      RegExp(r'^\s*(st|nd|rd|th|e|er|de|ste)?\s*$').hasMatch(text)
          ? text
          : '^${_group(text.trim(), _power)}',
    );
  }

  String done() {
    _lower();
    return _out
        .toString()
        .split('\n')
        .map((line) => line.replaceAll(RegExp(r'[ \t\u00a0]+'), ' ').trim())
        .join('\n')
        .trim();
  }
}

/// Puts [text] between parentheses unless it is one [term].
String _group(String text, [RegExp? term]) =>
    text.runes.length < 2 || (term ?? _number).hasMatch(text)
    ? text
    : '($text)';
final _number = RegExp(r'^\d+([.,]\d+)?$');

/// What can stand behind a sign for up or down and still read as one term.
final _power = RegExp(r'^[−-]?(\d+([.,]\d+)?|\p{L})$', unicode: true);
final _index = RegExp(r'^[\p{L}\p{N}]+$', unicode: true);

/// Formulas beside each other, so that a half times x is not one over two x.
String _row(Iterable<XmlElement> nodes) {
  final parts = [
    for (final node in nodes) (kind: node.kind, text: _formula(node)),
  ].where((part) => part.text.isNotEmpty).toList();
  final out = StringBuffer();
  for (final (i, (:kind, :text)) in parts.indexed) {
    final after = i > 0 && _ends.hasMatch(parts[i - 1].text);
    final before = i < parts.length - 1 && _starts.hasMatch(parts[i + 1].text);
    out.write(switch (kind) {
      'f' when after || before => '($text)',
      'sSup' || 'sSub' || 'sSubSup' when before => '$text ',
      _ => text,
    });
  }
  return out.toString();
}

final _starts = RegExp(r'^[\p{L}\p{N}(√]', unicode: true);
final _ends = RegExp(r'[\p{L}\p{N})]$', unicode: true);

/// A formula on one line, such as (a+b)/(2) or x^2.
String _formula(XmlElement node) {
  String part(String kind) => switch (node.child(kind)) {
    null => '',
    final inner => _formula(inner),
  };
  String raised(String sign, String kind) {
    final text = part(kind);
    return text.isEmpty
        ? ''
        : '$sign${_group(text, sign == '_' ? _index : _power)}';
  }

  String mark(String kind, String missing) =>
      node.child('${node.kind}Pr')?.child(kind)?.attr('val') ?? missing;

  return switch (node.kind) {
    't' => node.innerText,
    'f' => '${_group(part('num'))}/${_group(part('den'))}',
    'sSup' => '${_group(part('e'))}${raised('^', 'sup')}',
    'sSub' => '${_group(part('e'))}${raised('_', 'sub')}',
    'sSubSup' =>
      '${_group(part('e'))}${raised('_', 'sub')}${raised('^', 'sup')}',
    'rad' =>
      part('deg').isEmpty
          ? '√(${part('e')})'
          : 'root ${part('deg')} of (${part('e')})',
    'nary' =>
      '${mark('chr', '∫')}${raised('_', 'sub')}${raised('^', 'sup')} ${part('e')}',
    'd' =>
      '${mark('begChr', '(')}${[for (final e in node.childElements)
        if (e.kind == 'e') _formula(e)].join(mark('sepChr', '|'))}${mark('endChr', ')')}',
    'func' => '${part('fName')} ${part('e')}',
    'm' =>
      '[${[for (final row in node.childElements)
        if (row.kind == 'mr') row.childElements.map(_formula).join(', ')].join('; ')}]',
    final kind when kind.endsWith('Pr') => '',
    _ => _row(node.childElements),
  };
}

/// Puts blocks under each other. Lines that belong together, such as the items
/// of a list, stay close.
String _stacked(List<_Block> blocks) {
  final out = StringBuffer();
  for (final (i, block) in blocks.indexed) {
    if (i > 0) {
      out.write(block.close && blocks[i - 1].close ? '\n' : '\n\n');
    }
    out.write(block.text);
  }
  return out.toString();
}

typedef _Block = ({String text, bool close, bool heading});

_Block _paragraph(String text) => (text: text, close: false, heading: false);
_Block _item(String text) => (text: text, close: true, heading: false);

/// Rows of cells, read by [cell].
Iterable<_Block> _table(XmlElement table, String Function(XmlElement) cell) =>
    table.childElements
        .where(
          (row) => row.kind == 'tr' && row.child('trPr')?.child('del') == null,
        )
        // Reading a cell counts its list items, so it happens once.
        .map(
          (row) => [
            for (final part in row.childElements)
              if (part.kind == 'tc') cell(part),
          ],
        )
        .where((cells) => cells.any((text) => text.isNotEmpty))
        .map((cells) => _item(cells.join(' | ')));

String _numbered(int number, String? format) => switch (format) {
  'lowerLetter' || 'alphaLcPeriod' || 'alphaLcParenR' => _letters(number),
  'upperLetter' ||
  'alphaUcPeriod' ||
  'alphaUcParenR' => _letters(number).toUpperCase(),
  'lowerRoman' || 'romanLcPeriod' || 'romanLcParenR' => _roman(number),
  'upperRoman' ||
  'romanUcPeriod' ||
  'romanUcParenR' => _roman(number).toUpperCase(),
  _ => '$number',
};

String _roman(int number) {
  if (number < 1 || number > 3999) return '$number';
  final out = StringBuffer();
  var left = number;
  for (final (value, sign) in const [
    (1000, 'm'),
    (900, 'cm'),
    (500, 'd'),
    (400, 'cd'),
    (100, 'c'),
    (90, 'xc'),
    (50, 'l'),
    (40, 'xl'),
    (10, 'x'),
    (9, 'ix'),
    (5, 'v'),
    (4, 'iv'),
    (1, 'i'),
  ]) {
    while (left >= value) {
      out.write(sign);
      left -= value;
    }
  }
  return out.toString();
}

/// After z comes aa. A number far past that can't be meant as letters.
String _letters(int number) => number < 1 || number > 26 * 9
    ? '$number'
    : String.fromCharCode(97 + (number - 1) % 26) * ((number - 1) ~/ 26 + 1);

/// Cuts a paragraph that is too long to choose as a whole, at a space.
Iterable<_Block> _cut(_Block block) sync* {
  var text = block.text;
  while (text.length > 6000) {
    var at = text.lastIndexOf('. ', 4000) + 1;
    if (at < 2000) at = text.lastIndexOf(' ', 4000);
    if (at < 2000) break;
    yield _paragraph(text.substring(0, at));
    text = text.substring(at).trimLeft();
  }
  yield (text: text, close: block.close, heading: block.heading);
}

class _Word {
  _Word(this.file) {
    final path = file.main;
    document = file.read(path)!;
    final near = file.relations(path);
    XmlElement? other(String type) =>
        file.read(near.where((r) => r.type == type).firstOrNull?.path);
    for (final style in other('styles')?.childElements ?? <XmlElement>[]) {
      if (style.attr('styleId') case final id?) _styles[id] = style;
    }
    for (final entry in other('numbering')?.childElements ?? <XmlElement>[]) {
      if (entry.attr('abstractNumId') case final id?) {
        _shapes[id] = entry;
      } else if (entry.attr('numId') case final id?) {
        _lists[id] = entry;
      }
    }
  }

  final _Package file;
  late final XmlElement document;
  final _styles = <String, XmlElement>{};
  final _lists = <String, XmlElement>{}, _shapes = <String, XmlElement>{};

  /// How far each list is, per level.
  final _counts = <String, Map<int, int>>{};

  List<String> parts() {
    final blocks = _blocks(document.child('body')!);
    final parts = <List<_Block>>[];
    var length = 0;
    for (final block in blocks.expand(_cut)) {
      if (parts.isEmpty ||
          length + block.text.length > 4000 ||
          block.heading && length > 1500) {
        parts.add([]);
        length = 0;
      }
      parts.last.add(block);
      length += block.text.length;
    }
    return parts.map(_stacked).toList();
  }

  List<_Block> _blocks(XmlElement parent) => [
    for (final node in parent.childElements)
      ...switch (node.kind) {
        'p' => _paragraphs(node),
        'tbl' => _table(
          node,
          (cell) => _blocks(cell).map((b) => b.text.trim()).join(' '),
        ),
        // Text that was moved or removed, and copies for older versions.
        'del' || 'moveFrom' || 'Fallback' => const <_Block>[],
        _ => _blocks(node),
      },
  ];

  /// The paragraph, and after it the text boxes that hang on it.
  List<_Block> _paragraphs(XmlElement paragraph) {
    final line = _Line(), boxes = <_Block>[];
    void walk(XmlElement node, bool raised) {
      for (final part in node.childElements) {
        switch (part.kind) {
          case 'del' || 'moveFrom' || 'Fallback' || 'pPr' || 'rPr':
            break;
          case 'txbxContent':
            boxes.addAll(_blocks(part));
          case 'oMath':
            line.add(_formula(part));
          case 't':
            line.add(part.innerText, raised: raised);
          case 'tab':
            line.add(' ');
          case 'br' || 'cr':
            line.add('\n');
          case 'noBreakHyphen':
            line.add('-');
          case 'r':
            final look = part.child('rPr');
            if (look != null && look.on('vanish')) break;
            walk(part, look?.child('vertAlign')?.attr('val') == 'superscript');
          default:
            walk(part, raised);
        }
      }
    }

    walk(paragraph, false);
    final text = line.done();
    return [if (text.isNotEmpty) ?_dressed(paragraph, text), ...boxes];
  }

  /// The paragraph as a heading or as an item of a list, when it is one. Null
  /// for a line of the table of contents, which repeats the headings.
  _Block? _dressed(XmlElement paragraph, String text) {
    final own = paragraph.child('pPr');
    final styles = _lineage(own?.child('pStyle')?.attr('val'));
    final names = [
      for (final style in styles)
        style.child('name')?.attr('val')?.toLowerCase() ?? '',
    ];
    if (names.any((name) => RegExp(r'^toc \d').hasMatch(name))) return null;
    final looks = [own, for (final style in styles) style.child('pPr')];

    int? level;
    for (final look in looks) {
      level ??= int.tryParse(look?.child('outlineLvl')?.attr('val') ?? '');
    }
    for (final name in names) {
      final heading = RegExp(r'^heading (\d)').firstMatch(name);
      if (heading != null) level ??= int.parse(heading[1]!) - 1;
      if (name == 'title') level ??= 0;
    }
    final list = looks.map((look) => look?.child('numPr')).nonNulls;
    final id = list.map((n) => n.child('numId')?.attr('val')).nonNulls;
    final depth = list.map((n) => n.child('ilvl')?.attr('val')).nonNulls;
    final at = (int.tryParse(depth.firstOrNull ?? '') ?? 0).clamp(0, 8);
    final mark = _mark(id.firstOrNull, at);
    if (level != null && level < 9) {
      final title = text.replaceAll('\n', ' ');
      return (
        text: [
          '#' * min(6, level + 1),
          if (mark != null && mark != '-') mark,
          title,
        ].join(' '),
        close: false,
        heading: true,
      );
    }
    return mark == null ? _paragraph(text) : _item('${'  ' * at}$mark $text');
  }

  /// A style and those it builds on.
  List<XmlElement> _lineage(String? id) {
    final found = <XmlElement>[];
    var style = _styles[id];
    while (style != null && !found.contains(style)) {
      found.add(style);
      style = _styles[style.child('basedOn')?.attr('val')];
    }
    return found;
  }

  /// What stands before an item, such as "3.1". Exercises are often numbered
  /// this way only.
  String? _mark(String? id, int level) {
    final list = _lists[id];
    if (id == null || id == '0') return null;
    if (list == null) return '-';
    final shape = list.child('abstractNumId')?.attr('val');
    XmlElement? at(XmlElement? parent, String kind, int level) => parent
        ?.childElements
        .where((e) => e.kind == kind && e.attr('ilvl') == '$level')
        .firstOrNull;
    XmlElement? change(int level) => at(list, 'lvlOverride', level);
    XmlElement? look(int level) =>
        change(level)?.child('lvl') ?? at(_shapes[shape], 'lvl', level);
    String? format(int level) => look(level)?.child('numFmt')?.attr('val');
    int start(int level) {
      final own = change(level)?.child('startOverride');
      final first = own ?? look(level)?.child('start');
      return int.tryParse(first?.attr('val') ?? '') ?? 1;
    }

    if (format(level) == 'none') return null;
    if (format(level) case null || 'bullet') return '-';
    // Lists with the same shape count on, unless one says where it starts.
    final counts = _counts.putIfAbsent(
      list.child('lvlOverride') == null ? 'shape $shape' : id,
      () => {},
    );
    counts.update(level, (n) => n + 1, ifAbsent: () => start(level));
    counts.removeWhere((other, _) => other > level);
    final shown = look(level)?.child('lvlText')?.attr('val');
    final mark = (shown ?? '%${level + 1}.').replaceAllMapped(
      RegExp('%([1-9])'),
      (match) {
        final other = int.parse(match[1]!) - 1;
        return _numbered(counts[other] ?? start(other), format(other));
      },
    ).trim();
    return mark.isEmpty ? null : mark;
  }
}

List<String> _slides(_Package file) {
  final path = file.main;
  final targets = {for (final r in file.relations(path)) r.id: r.path};
  final order = file.read(path)!.child('sldIdLst');
  return [
    for (final slide in order?.childElements ?? const <XmlElement>[])
      // A slide has a number of its own as well, also called "id".
      _slide(
        file,
        targets[slide.attributes
            .firstWhere((a) => a.name.local == 'id' && a.name.prefix != null)
            .value]!,
      ),
  ];
}

String _slide(_Package file, String path) {
  final near = file.relations(path);
  final titles = <_Block>[], rest = <_Block>[];

  void walk(XmlElement node) {
    for (final part in node.childElements) {
      switch (part.kind) {
        case 'Fallback':
          break;
        case 'sp':
          final place = _place(part);
          if (const {'sldNum', 'ftr', 'dt', 'hdr'}.contains(place)) break;
          final title = place == 'title' || place == 'ctrTitle';
          (title ? titles : rest).addAll(
            _shape(part, list: const {'body', 'obj'}.contains(place)),
          );
        case 'tbl':
          rest.addAll(
            _table(
              part,
              (cell) => _shape(cell).map((b) => b.text.trim()).join(' '),
            ),
          );
        case 'relIds':
          // A diagram of text, which lives in a file of its own.
          final data = near.where((r) => r.id == part.attr('dm')).firstOrNull;
          for (final point
              in file.read(data?.path)?.all('pt') ?? const <XmlElement>[]) {
            final text = _shape(point).map((b) => b.text).join(' ');
            if (text.isNotEmpty) rest.add(_item('- $text'));
          }
        default:
          walk(part);
      }
    }
  }

  walk(file.read(path)!);
  final notes = [
    for (final r in near.where((r) => r.type == 'notesSlide'))
      for (final shape in file.read(r.path)?.all('sp') ?? const <XmlElement>[])
        if (_place(shape) == 'body') ..._shape(shape),
  ];
  return _stacked([
    ...titles,
    ...rest,
    if (notes.isNotEmpty) ...[_paragraph('Speaker notes:'), ...notes],
  ]);
}

/// What a shape is for, such as "title". Null for one the author drew.
String? _place(XmlElement shape) =>
    switch (shape.child('nvSpPr')?.child('nvPr')?.child('ph')) {
      null => null,
      final place => place.attr('type') ?? 'obj',
    };

/// The paragraphs of a shape or a cell. Those of a [list] have a bullet unless
/// they say otherwise.
List<_Block> _shape(XmlElement shape, {bool list = false}) {
  final counts = <int, int>{};
  final found = <_Block>[];
  final paragraphs = shape.all('p').toList();
  final single = paragraphs.length == 1;
  for (final paragraph in paragraphs) {
    final line = _Line();
    void walk(XmlElement node) {
      for (final part in node.childElements) {
        switch (part.kind) {
          case 'pPr' || 'rPr' || 'endParaRPr' || 'Fallback':
            break;
          case 'oMath':
            line.add(_formula(part));
          case 'br':
            line.add('\n');
          case 'r' || 'fld':
            final rise = part.child('rPr')?.attr('baseline') ?? '';
            line.add(
              part.child('t')?.innerText ?? '',
              raised: (double.tryParse(rise.replaceAll('%', '')) ?? 0) > 0,
            );
          default:
            walk(part);
        }
      }
    }

    walk(paragraph);
    final text = line.done();
    if (text.isEmpty) continue;
    final look = paragraph.child('pPr');
    final level = (int.tryParse(look?.attr('lvl') ?? '') ?? 0).clamp(0, 8);
    counts.removeWhere((other, _) => other > level);
    final indent = '  ' * level;
    if (look?.child('buAutoNum') case final auto?) {
      final number = counts.update(
        level,
        (n) => n + 1,
        ifAbsent: () => int.tryParse(auto.attr('startAt') ?? '') ?? 1,
      );
      found.add(_item('$indent${_numbered(number, auto.attr('type'))}. $text'));
    } else if (look?.child('buChar') != null ||
        list && !single && look?.child('buNone') == null) {
      counts.remove(level);
      found.add(_item('$indent- $text'));
    } else {
      found.add(_paragraph(text));
    }
  }
  return found;
}
