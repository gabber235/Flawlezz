import 'dart:convert';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:http/http.dart' as http;
import 'package:learner_ui/picture.dart';
import 'package:learner_ui/source.dart';

import 'package:material_ui/material_ui.dart' show Icons;

import 'auth.dart';
import 'office_text.dart';
import 'pdf_text.dart';
import 'picture.dart';

const _readable = XTypeGroup(
  label: 'Documents and presentations',
  extensions: ['pdf', 'docx', 'pptx', 'txt', 'md', 'markdown'],
  uniformTypeIdentifiers: [
    'com.adobe.pdf',
    'org.openxmlformats.wordprocessingml.document',
    'org.openxmlformats.presentationml.presentation',
    'public.plain-text',
    'net.daringfireball.markdown',
  ],
  mimeTypes: [
    'application/pdf',
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'application/vnd.openxmlformats-officedocument.presentationml.presentation',
    'text/plain',
    'text/markdown',
  ],
);

/// Formats that are known, only to say what to do instead.
const _older = {'doc', 'ppt'};

/// Whether [file] is a document to open, or to explain.
bool isDocument(XFile file) {
  final extension = _extension(file);
  return _readable.extensions!.contains(extension) ||
      _older.contains(extension);
}

String _extension(XFile file) =>
    file.name.contains('.') ? file.name.split('.').last.toLowerCase() : '';

/// Lets the learner choose documents. Nothing leaves this device yet.
Future<List<ReadSource>> pickDocuments() async => [
  for (final file in await openFiles(acceptedTypeGroups: [_readable]))
    () => readDocument(file),
];

/// Reads files that were dropped in a conversation: pictures and documents.
List<Reading> readDropped(List<XFile> files) => [
  for (final file in files)
    isDocument(file)
        ? () async => AttachedText(await readDocument(file))
        : pictureOf(() => droppedPicture(file)),
];

/// Documents as something to send along.
final documentSource = AttachmentSource(
  label: 'Choose documents',
  icon: Icons.description_outlined,
  take: () async => [
    for (final read in await pickDocuments())
      () async => AttachedText(await read()),
  ],
);

/// Reads the whole text of a document on this device.
Future<SourceFile> readDocument(XFile file) async {
  Future<SourceFile> read(
    Future<List<String>> Function(Uint8List) pages,
    DocumentUnit unit,
  ) async => SourceFile(
    name: file.name,
    pages: _filled(file, await pages(await _bytes(file))),
    unit: unit,
  );
  try {
    switch (_extension(file)) {
      case 'pdf':
        final bytes = await _bytes(file);
        // One without any text is a scan, which the tutor can look at.
        return SourceFile(
          name: file.name,
          pages: await pdfPages(bytes),
          original: bytes,
        );
      case 'docx':
        return await read(wordParts, DocumentUnit.part);
      case 'pptx':
        return await read(slideTexts, DocumentUnit.slide);
      case final old when _older.contains(old):
        throw LibraryFailure(
          '${file.name} uses an older format. Save it as .docx or .pptx and add the new file.',
        );
      case final plain when _readable.extensions!.contains(plain):
        return await read(
          (bytes) async => bytes.contains(0)
              ? throw const FormatException()
              : plainParts(utf8.decode(bytes)),
          DocumentUnit.part,
        );
    }
  } on PdfFailure catch (failure) {
    throw LibraryFailure(switch (failure) {
      PdfFailure.locked =>
        '${file.name} needs a password. Save a copy without one and add that copy.',
      PdfFailure.damaged =>
        '${file.name} couldn’t be opened. Try another copy.',
    });
  } on OfficeFailure {
    throw LibraryFailure(
      '${file.name} couldn’t be opened. It may be damaged or need a password. Save a new copy without a password and add it.',
    );
  } on FormatException {
    throw LibraryFailure(
      '${file.name} couldn’t be read. Save it as UTF-8 text or paste its contents.',
    );
  } on LibraryFailure {
    rethrow;
  } on Exception {
    // Such as a folder, or a file that is no longer there.
    throw LibraryFailure('${file.name} couldn’t be opened. Try another copy.');
  }
  throw const LibraryFailure(
    'Choose a PDF, Word (.docx), PowerPoint (.pptx), text (.txt) or Markdown (.md or .markdown) file.',
  );
}

List<String> _filled(XFile file, List<String> pages) =>
    pages.every((page) => page.trim().isEmpty)
    ? throw LibraryFailure('${file.name} has no text to read.')
    : pages;

Future<Uint8List> _bytes(XFile file) async {
  const cap = 100 * 1024 * 1024;
  Never refuse() => throw LibraryFailure(
    '${file.name} is too large. Choose a file of 100 MB or less.',
  );
  if (await file.length() > cap) refuse();
  final bytes = BytesBuilder(copy: false);
  await for (final part in file.openRead()) {
    if (bytes.length + part.length > cap) refuse();
    bytes.add(part);
  }
  return bytes.takeBytes();
}

/// A row of the Library as the server lists it.
SavedSource savedSource(Object? row) => switch (row) {
  {
    'id': String id,
    'title': String title,
    'chars': num chars,
    'createdAt': num time,
  }
      when id.isNotEmpty &&
          title.trim().isNotEmpty &&
          chars.isFinite &&
          chars >= 0 &&
          time.abs() <= 8640000000000000 =>
    (
      id: id,
      title: title,
      characters: chars.toInt(),
      addedAt: DateTime.fromMillisecondsSinceEpoch(time.toInt()),
    ),
  _ => throw AuthFailure.unavailable,
};

/// Keeps a whole document in the learner's Library, where the tutor can read
/// it. Repeating it with the same [key] keeps it once.
Future<SavedSource> keepDocument(Auth auth, SourceFile file, String key) async {
  try {
    final client = Convex(auth, await auth.jwt());
    final stored = switch (file.original) {
      null => null,
      final bytes => await _store(auth, client, bytes),
    };
    return savedSource(
      await client.action('materials:addDocument', {
        'saveKey': key,
        'title': file.title,
        'unit': file.unit.name,
        'pages': file.pages,
        'file': ?stored,
      }, patience: const Duration(minutes: 2)),
    );
  } on MaterialFailure catch (reason) {
    throw LibraryFailure(switch (reason) {
      MaterialFailure.tooLong ||
      MaterialFailure.empty => '${file.name}: ${reason.message}',
      _ => reason.message,
    });
  } on Exception catch (error) {
    if (error == AuthFailure.expired) rethrow;
    throw LibraryFailure(
      'Couldn’t send ${file.name}. Check your connection and try again.',
    );
  }
}

/// Uploads a file to an address that the server gives out for it.
Future<String> _store(Auth auth, Convex client, Uint8List bytes) async {
  final address = await client.mutation('materials:uploadUrl', {});
  if (address is! String) throw AuthFailure.unavailable;
  final request = http.Request('POST', Uri.parse(address))
    ..headers['Content-Type'] = 'application/pdf'
    ..bodyBytes = bytes;
  final response = await auth.client
      .send(request)
      .then(http.Response.fromStream)
      .timeout(const Duration(minutes: 5));
  if (response.statusCode == 200) {
    if (jsonDecode(response.body) case {'storageId': final String id}) {
      return id;
    }
  }
  throw AuthFailure.unavailable;
}
