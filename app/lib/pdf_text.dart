import 'dart:ffi';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:image/image.dart' as jpeg;
import 'package:pdfium_flutter/pdfium_flutter.dart';

/// Why a PDF could not be read.
enum PdfFailure implements Exception { damaged, locked }

/// The text of every page of a PDF, in order, read on this device. A page of
/// only pictures is empty.
Future<List<String>> pdfPages(Uint8List bytes) {
  final read = _reading.then((_) => Isolate.run(() => tidyPages(_read(bytes))));
  _reading = read.then((_) {}, onError: (_) {});
  return read;
}

/// One page of a PDF as a JPEG on white paper, with its longest side at [side].
Future<Uint8List> pdfPicture(Uint8List bytes, int page, {required int side}) {
  final read = _reading.then(
    (_) => Isolate.run(
      () => _open(bytes, (pdf, at) => _drawn(pdf, at, page, side)),
    ),
  );
  _reading = read.then((_) {}, onError: (_) {});
  return read;
}

/// The last read, done or not. PDFium allows one thread at a time in the whole
/// process, and a learner can leave during a long read and start another.
Future<void> _reading = Future.value();

List<String> _read(Uint8List bytes) => _open(
  bytes,
  (pdf, document) => [
    for (var i = 0; i < pdf.FPDF_GetPageCount(document); i++)
      _page(pdf, document, i),
  ],
);

T _open<T>(Uint8List bytes, T Function(PDFium, FPDF_DOCUMENT) read) {
  final pdf = getPdfium();
  // Loading the engine again is harmless: it is one per process.
  pdf.FPDF_InitLibrary();
  // The document reads from this memory until it is closed.
  final data = malloc<Uint8>(max(1, bytes.length));
  try {
    data.asTypedList(bytes.length).setAll(0, bytes);
    final document = pdf.FPDF_LoadMemDocument64(
      data.cast(),
      bytes.length,
      nullptr,
    );
    if (document == nullptr) {
      throw pdf.FPDF_GetLastError() == FPDF_ERR_PASSWORD
          ? PdfFailure.locked
          : PdfFailure.damaged;
    }
    try {
      return read(pdf, document);
    } finally {
      pdf.FPDF_CloseDocument(document);
    }
  } finally {
    malloc.free(data);
  }
}

Uint8List _drawn(PDFium pdf, FPDF_DOCUMENT document, int index, int side) {
  final page = pdf.FPDF_LoadPage(document, index);
  if (page == nullptr) throw PdfFailure.damaged;
  try {
    final (wide, high) = (
      pdf.FPDF_GetPageWidthF(page),
      pdf.FPDF_GetPageHeightF(page),
    );
    final scale = side / max(wide, high);
    if (!scale.isFinite || scale <= 0) throw PdfFailure.damaged;
    final width = max(1, (wide * scale).round());
    final height = max(1, (high * scale).round());
    final bitmap = pdf.FPDFBitmap_Create(width, height, 1);
    if (bitmap == nullptr) throw PdfFailure.damaged;
    try {
      pdf
        ..FPDFBitmap_FillRect(bitmap, 0, 0, width, height, 0xffffffff)
        ..FPDF_RenderPageBitmap(
          bitmap,
          page,
          0,
          0,
          width,
          height,
          0,
          FPDF_ANNOT | FPDF_REVERSE_BYTE_ORDER,
        );
      final stride = pdf.FPDFBitmap_GetStride(bitmap);
      final pixels = pdf.FPDFBitmap_GetBuffer(
        bitmap,
      ).cast<Uint8>().asTypedList(stride * height);
      return jpeg.encodeJpg(
        jpeg.Image.fromBytes(
          width: width,
          height: height,
          // The encoder must not read memory that PDFium still owns.
          bytes: Uint8List.fromList(pixels).buffer,
          rowStride: stride,
          numChannels: 4,
        ),
        quality: 82,
      );
    } finally {
      pdf.FPDFBitmap_Destroy(bitmap);
    }
  } finally {
    pdf.FPDF_ClosePage(page);
  }
}

String _page(PDFium pdf, FPDF_DOCUMENT document, int index) {
  final page = pdf.FPDF_LoadPage(document, index);
  if (page == nullptr) return '';
  try {
    final text = pdf.FPDFText_LoadPage(page);
    if (text == nullptr) return '';
    try {
      final count = pdf.FPDFText_CountChars(text);
      if (count <= 0) return '';
      // UTF-16 and a closing zero. One character can need two units.
      final room = count * 2 + 1;
      final buffer = calloc<Uint16>(room);
      try {
        final written = pdf.FPDFText_GetText(
          text,
          0,
          count,
          buffer.cast<UnsignedShort>(),
        );
        return written <= 1
            ? ''
            : String.fromCharCodes(buffer.asTypedList(room), 0, written - 1);
      } finally {
        calloc.free(buffer);
      }
    } finally {
      pdf.FPDFText_ClosePage(text);
    }
  } finally {
    pdf.FPDF_ClosePage(page);
  }
}

/// Undoes what a page layout does to text: words cut at a line end, sentences
/// spread over lines, and the same header or footer on every page.
List<String> tidyPages(List<String> pages) {
  final all = [
    for (final page in pages)
      page
          .replaceAll(RegExp(r'\r\n?|\f'), '\n')
          // PDFium's mark for a hyphen that only cuts a word at a line end.
          .replaceAll(RegExp('[\u0002\uFFFE]\n?'), '')
          .split('\n')
          .map((line) => line.replaceAll(RegExp(r'[ \t\u00a0]+'), ' ').trim())
          .toList(),
  ];
  for (final lines in all) {
    while (lines.isNotEmpty && lines.first.isEmpty) {
      lines.removeAt(0);
    }
    while (lines.isNotEmpty && lines.last.isEmpty) {
      lines.removeLast();
    }
  }
  _dropRepeated(all, (lines) => lines.first, (lines) => lines.removeAt(0));
  _dropRepeated(all, (lines) => lines.last, (lines) => lines.removeLast());
  return [for (final lines in all) _joined(lines)];
}

/// Drops an edge line that most pages share. A number counts as shared when it
/// goes up with the page and is written as a page number. Any other number is
/// content: a worksheet can have one numbered exercise on each page.
void _dropRepeated(
  List<List<String>> pages,
  String Function(List<String>) edge,
  void Function(List<String>) drop,
) {
  final filled = [
    for (final (index, lines) in pages.indexed)
      if (lines.length > 1) (lines: lines, shapes: _shapes(edge(lines), index)),
  ];
  if (filled.length < 4) return;
  final counts = <String, int>{};
  for (final shape in filled.expand((page) => page.shapes)) {
    counts.update(shape, (n) => n + 1, ifAbsent: () => 1);
  }
  for (final (:lines, :shapes) in filled) {
    if (shapes.any((shape) => counts[shape]! > filled.length * .6)) drop(lines);
  }
}

/// Whether a line reads as a page number before and after the number itself:
/// "3", "3 / 10", "3 of 10", "Page 3" or "Soil science · 3".
bool _isPagination(String before, String after) {
  final words = RegExp(r'\p{L}', unicode: true);
  if (!words.hasMatch(before + after)) return true;
  return RegExp(
        r'(^|\P{L})(page|pg|p|pagina|página|pág|blz|bladzijde|seite)\.?\s*$',
        unicode: true,
        caseSensitive: false,
      ).hasMatch(before) ||
      after.trim().isEmpty && RegExp(r'[|·•–—]\s*$').hasMatch(before) ||
      before.trim().isEmpty &&
          (RegExp(r'^\s*[|·•–—]').hasMatch(after) ||
              RegExp(r'^\s*(of|van|von|de|sur)\s*\d+$').hasMatch(after));
}

/// The line itself, and the line with each page number told from its page's
/// [index].
Set<String> _shapes(String line, int index) => {
  line,
  for (final number in RegExp(r'\d{1,6}').allMatches(line))
    if (_isPagination(
      line.substring(0, number.start),
      line.substring(number.end),
    ))
      line.replaceRange(
        number.start,
        number.end,
        '\u0000${int.parse(number[0]!) - index}',
      ),
};

/// The line length that half of the page's characters reach. One long table row
/// or many short labels do not move it, unlike the longest or middle line.
int _textWidth(List<String> lines) {
  final lengths = [for (final line in lines) line.length]..sort();
  final half = lengths.fold(0, (sum, length) => sum + length) / 2;
  var seen = 0;
  for (final length in lengths.reversed) {
    seen += length;
    if (seen >= half) return length;
  }
  return 0;
}

/// Puts a sentence back on one line. A line goes on when it is about as long
/// as the page's running text and the next starts in lower case.
String _joined(List<String> lines) {
  final width = _textWidth(lines);
  final out = StringBuffer();
  for (final (i, line) in lines.indexed) {
    out.write(line);
    if (i == lines.length - 1) break;
    final next = lines[i + 1];
    final goesOn =
        // Shorter lines are more likely a list or a slide than running text.
        width >= 30 &&
        line.length > width * .6 &&
        RegExp(r'^\p{Ll}', unicode: true).hasMatch(next) &&
        !RegExp(r'[.!?:]$').hasMatch(line);
    out.write(goesOn ? ' ' : '\n');
  }
  return out.toString().trim();
}
