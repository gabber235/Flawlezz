import 'dart:convert';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:learner_ui/connection.dart' show paymentLabel;
import 'package:learner_ui/library.dart';
import 'package:learner_ui/picture.dart' show PictureFailure;
import 'package:material_ui/material_ui.dart';

import 'auth.dart';
import 'file_drop.dart';
import 'office_text.dart';
import 'pdf_text.dart';
import 'picture.dart' show pictureSide;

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

/// Formats that the Library knows, only to say what to do instead.
const _older = {'doc', 'ppt'};

/// Whether [file] is one for the Library to open, or to explain.
bool isSource(XFile file) {
  final extension = _extension(file);
  return _readable.extensions!.contains(extension) ||
      _older.contains(extension);
}

String _extension(XFile file) =>
    file.name.contains('.') ? file.name.split('.').last.toLowerCase() : '';

/// Reads what was dropped, one file at a time.
Future<SourceFile> droppedSource(List<XFile> files) => files.length > 1
    ? throw LibraryFailure(PictureFailure.several.message)
    : readSource(files.single);

Future<SourceFile?> pickSource() async {
  final file = await openFile(acceptedTypeGroups: [_readable]);
  return file == null ? null : readSource(file);
}

/// Decode locally. No file path or bytes are uploaded by opening the picker.
Future<SourceFile> readSource(XFile file) async {
  if (!isSource(file)) {
    throw const LibraryFailure(
      'Choose a PDF, Word (.docx), PowerPoint (.pptx), text (.txt) or Markdown (.md or .markdown) file.',
    );
  }
  switch (_extension(file)) {
    case 'pdf':
      return _readPdf(file);
    case 'docx':
      return _readOffice(file, wordParts, DocumentUnit.part);
    case 'pptx':
      return _readOffice(file, slideTexts, DocumentUnit.slide);
    case final old when _older.contains(old):
      throw const LibraryFailure(
        'This file uses an older format. Save Word files as .docx and PowerPoint files as .pptx. Then choose the new file.',
      );
  }
  final bytes = await _bytes(
    file,
    1024 * 1024,
    'Choose a text file up to 1 MB or paste the part you need.',
  );
  try {
    if (bytes.contains(0)) throw const FormatException();
    return SourceFile(name: file.name, text: utf8.decode(bytes));
  } on FormatException {
    throw const LibraryFailure(
      'Save the file as UTF-8 text or paste its contents.',
    );
  }
}

Future<SourceFile> _readPdf(XFile file) async {
  final bytes = await _bytes(
    file,
    100 * 1024 * 1024,
    'Choose a PDF up to 100 MB.',
  );
  final List<String> pages;
  try {
    pages = await pdfPages(bytes);
  } on PdfFailure catch (failure) {
    throw LibraryFailure(switch (failure) {
      PdfFailure.locked =>
        'This PDF needs a password. Save a copy without a password and choose that copy.',
      PdfFailure.damaged => 'This PDF couldn’t be opened. Try another copy.',
    });
  }
  return SourceFile.paged(
    name: file.name,
    pages: pages,
    picture: (page) => pdfPicture(bytes, page, side: pictureSide),
  );
}

Future<SourceFile> _readOffice(
  XFile file,
  Future<List<String>> Function(Uint8List) read,
  DocumentUnit unit,
) async {
  final bytes = await _bytes(
    file,
    100 * 1024 * 1024,
    'This file is too large. Choose a file up to 100 MB.',
  );
  final List<String> pages;
  try {
    pages = await read(bytes);
  } on OfficeFailure {
    throw const LibraryFailure(
      'Can’t open this file. It may be damaged or need a password. Try saving a new copy without a password.',
    );
  }
  if (pages.every((page) => page.isEmpty)) {
    throw const LibraryFailure(
      'No text found in this file. The Library can’t read text in pictures.',
    );
  }
  return SourceFile.paged(name: file.name, pages: pages, unit: unit);
}

Future<Uint8List> _bytes(XFile file, int cap, String tooBig) async {
  if (await file.length() > cap) throw LibraryFailure(tooBig);
  final bytes = BytesBuilder(copy: false);
  await for (final part in file.openRead()) {
    if (bytes.length + part.length > cap) throw LibraryFailure(tooBig);
    bytes.add(part);
  }
  return bytes.takeBytes();
}

SavedSource _source(Object? row) => switch (row) {
  {
    'id': String id,
    'title': String title,
    'chars': num chars,
    'createdAt': num time,
  }
      when id.isNotEmpty &&
          title.trim().isNotEmpty &&
          chars.isFinite &&
          chars > 0 &&
          time.abs() <= 8640000000000000 =>
    (
      id: id,
      title: title,
      characters: chars.toInt(),
      addedAt: DateTime.fromMillisecondsSinceEpoch(time.toInt()),
    ),
  _ => throw AuthFailure.unavailable,
};

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({
    super.key,
    required this.auth,
    required this.provider,
    required this.back,
    this.enter,
    this.add,
    required this.onExpired,
    this.attach = false,
    this.ask,
    this.dropped,
    this.showPage,
    this.launchKeys,
  }) : assert((enter == null) != (add == null));
  final Auth auth;
  final String provider;
  final VoidCallback back, onExpired;

  /// Keys of lessons that were asked for, by source and question.
  final Map<(String, String), String>? launchKeys;

  /// Opens a lesson that was started here.
  final Future<void> Function(ActiveLesson)? enter;

  /// Gives the chosen text to the lesson this was opened from instead.
  final ValueChanged<SavedSource>? add;

  /// Opens as a picker for the tutor's composer, and [back] returns there.
  /// Choosing a material still starts its own lesson through [enter].
  final bool attach;

  /// The composer's draft, which goes along as the first message.
  final TextEditingController? ask;

  /// Adds one page of a document to the unsent message as a picture, and goes
  /// back there.
  final ValueChanged<Uint8List>? showPage;

  /// What was dropped on the page this was opened from, to add first.
  final List<XFile>? dropped;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  List<SavedSource>? sources;
  SourceLimits limits = (title: 120, text: 40000, sources: 100, total: 1000000);
  String? error;
  bool expired = false;
  late var dropped = _reader(widget.dropped);

  static Future<SourceFile> Function()? _reader(List<XFile>? files) =>
      files == null ? null : () => droppedSource(files);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<T> _call<T>(Future<T> Function(Convex) action) async {
    try {
      final token = await widget.auth.jwt();
      if (!mounted || expired) throw AuthFailure.expired;
      return await action(Convex(widget.auth, token));
    } on AuthFailure catch (failure) {
      if (mounted && !expired && failure == AuthFailure.expired) {
        expired = true;
        setState(() => sources = null);
        widget.onExpired();
      }
      throw LibraryFailure(failure.message);
    } on LessonRejection catch (reason) {
      throw LibraryFailure(reason.message);
    } on MaterialFailure catch (reason) {
      throw LibraryFailure(reason.message);
    }
  }

  Future<void> _load() async {
    setState(() => error = null);
    try {
      final result = await _call((client) => client.query('materials:list'));
      if (!mounted || expired) return;
      if (result
          case {
            'materials': List rows,
            'limits': {
              'titleChars': num title,
              'textChars': num text,
              'count': num count,
              'totalChars': num total,
            },
          }
          when title.isFinite &&
              title > 0 &&
              text.isFinite &&
              text > 0 &&
              count.isFinite &&
              count > 0 &&
              total.isFinite &&
              total > 0) {
        final loaded = rows.map(_source).toList();
        setState(() {
          limits = (
            title: title.toInt(),
            text: text.toInt(),
            sources: count.toInt(),
            total: total.toInt(),
          );
          sources = loaded;
        });
      } else {
        throw AuthFailure.unavailable;
      }
    } on Exception catch (e) {
      if (mounted && !expired) {
        setState(
          () => error = e is LibraryFailure
              ? e.message
              : 'Couldn’t open your Library. Check your connection and try again.',
        );
      }
    }
  }

  Future<String> _read(SavedSource source) => _call((client) async {
    final row = await client.query('materials:get', {'id': source.id});
    if (row == null) throw LibraryFailure(MaterialFailure.removed.message);
    if (row case {
      'id': String id,
      'text': String text,
    } when id == source.id && text.isNotEmpty) {
      return text;
    }
    throw AuthFailure.unavailable;
  });

  Future<SavedSource> _save(SourceDraft draft, String key) => _call((
    client,
  ) async {
    final row = _source(
      await client.mutation('materials:create', {
        'title': draft.title,
        'text': draft.text,
        'saveKey': key,
      }),
    );
    if (mounted && !expired) {
      setState(() => sources = [row, ...sources!.where((s) => s.id != row.id)]);
    }
    return row;
  });

  Future<void> _delete(SavedSource source) => _call((client) async {
    await client.mutation('materials:remove', {'id': source.id});
    if (mounted && !expired) {
      setState(
        () => sources = sources!.where((s) => s.id != source.id).toList(),
      );
    }
  });

  Future<void> _study(SavedSource source, String key, String ask) =>
      _call((client) async {
        final result = await client.mutation('materials:study', {
          'id': source.id,
          'provider': widget.provider,
          'launchKey': key,
          if (ask.isNotEmpty) 'ask': ask,
        });
        if (!mounted || expired) return;
        if (result case {'threadId': String thread} when thread.isNotEmpty) {
          await widget.enter!((
            threadId: thread,
            provider: widget.provider,
            tutorFirst: true,
            title: source.title,
          ));
        } else {
          throw AuthFailure.unavailable;
        }
      });

  @override
  Widget build(BuildContext context) => FileDrop(
    pictures: false,
    onDrop: (files) => setState(() => dropped = _reader(files)),
    child: _stage(),
  );

  Widget _stage() => LibraryStage(
    payment: paymentLabel(widget.provider),
    launchKeys: widget.launchKeys,
    sources: sources,
    limits: limits,
    error: error,
    retry: _load,
    back: widget.back,
    read: _read,
    pick: pickSource,
    dropped: dropped,
    showPage: widget.showPage,
    save: _save,
    delete: _delete,
    study: widget.add == null ? _study : null,
    add: widget.add,
    attach: widget.attach || widget.add != null,
    ask: widget.ask,
  );
}
