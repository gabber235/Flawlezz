import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'pdf_text.dart' show PdfFailure, tidyPages;

/// `web/pdf_reader.js`, loaded with the first PDF.
extension type _Reader(JSObject _) implements JSObject {
  external JSPromise<JSArray<JSString>> pages(JSUint8Array bytes);
  external JSPromise<JSUint8Array> picture(
    JSUint8Array bytes,
    int index,
    int side,
  );
}

Future<T> _read<T>(Future<T> Function(_Reader reader) read) async {
  try {
    final address = Uri.parse(
      web.document.baseURI,
    ).resolve('pdf_reader.js').toString();
    return await read(_Reader(await importModule(address.toJS).toDart));
  } on Object catch (error) {
    throw switch (error) {
      final JSObject refused
          when refused.getProperty<JSAny?>('name'.toJS).dartify() ==
              'PasswordException' =>
        PdfFailure.locked,
      _ => PdfFailure.damaged,
    };
  }
}

Future<List<String>> pdfPages(Uint8List bytes) => _read(
  (reader) async => tidyPages([
    for (final page in (await reader.pages(bytes.toJS).toDart).toDart)
      page.toDart,
  ]),
);

Future<Uint8List> pdfPicture(Uint8List bytes, int page, {required int side}) =>
    _read(
      (reader) async =>
          (await reader.picture(bytes.toJS, page, side).toDart).toDart,
    );
