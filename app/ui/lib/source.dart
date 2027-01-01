import 'dart:typed_data';

/// A source as listed, without its text. [characters] counts Unicode code
/// points, as every limit does. A scanned document has none.
typedef SavedSource = ({
  String id,
  String title,
  int characters,
  DateTime addedAt,
});

typedef SourceDraft = ({String title, String text});

/// What the pages of a document are.
enum DocumentUnit {
  page,
  slide,

  /// A piece that the document itself doesn't know.
  part,
}

/// A document the learner picked, already turned into text on this device.
class SourceFile {
  const SourceFile({
    required this.name,
    required this.pages,
    this.unit = DocumentUnit.page,
    this.original,
  });

  final String name;

  /// The text of each page, where a page of only pictures is empty.
  final List<String> pages;
  final DocumentUnit unit;

  /// The file itself, when the tutor can look at its pages too.
  final Uint8List? original;

  /// The name without its extension.
  String get title {
    final stem = name.replaceFirst(RegExp(r'\.[^.]+$'), '').trim();
    return stem.isEmpty ? name : stem;
  }
}

/// Reads one file that the learner chose. Throws a [LibraryFailure] when that
/// does not work.
typedef ReadSource = Future<SourceFile> Function();

/// Why something in the library failed, in words for the learner.
class LibraryFailure implements Exception {
  const LibraryFailure(this.message);
  final String message;

  @override
  String toString() => 'LibraryFailure: $message';
}
