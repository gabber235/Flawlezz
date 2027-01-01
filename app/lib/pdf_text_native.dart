import 'dart:ffi';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:pdfium_flutter/pdfium_flutter.dart';

import 'pdf_text.dart' show PdfFailure, tidyPages;

Future<List<String>> pdfPages(Uint8List bytes) {
  final read = _reading.then((_) => Isolate.run(() => tidyPages(_read(bytes))));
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
