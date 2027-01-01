import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show IconData;

import 'conversation.dart';
import 'source.dart';

/// Why a picture could not be shown to the tutor. Nothing was sent.
enum PictureFailure implements Exception {
  unreadable('Can’t open this picture. Try a JPEG or PNG.'),
  blocked('Allow camera access in Settings to take a photo.'),
  offline('Couldn’t send your picture. Check your connection and try again.'),
  blank('Draw something first.'),
  crowded('You can add up to 10 files to one message.'),
  unusable(
    'Can’t open this file. Try a picture, PDF, Word (.docx), PowerPoint (.pptx), text (.txt) or Markdown (.md or .markdown) file.',
  ),
  tooMany('Too many unsent pictures. Try again later.'),
  gone('Send your picture again.');

  const PictureFailure(this.message);
  final String message;
}

/// How the server knows an upload: the name to send it by, and the address the
/// message will show it at.
typedef Upload = ({String name, String url});

/// Something that goes along with the next message.
sealed class Attachment {
  /// Tells this one apart. A document that is handed over twice by this key
  /// is saved once.
  final String key = base64Url.encode(
    List.generate(18, (_) => _random.nextInt(256)),
  );
  static final _random = Random.secure();

  /// What the message said when this was last sent along, and null before.
  String? _sentWith;
}

/// A JPEG that is ready to send.
class AttachedPicture extends Attachment {
  AttachedPicture(this.bytes);
  final Uint8List bytes;

  /// The server makes one message of an upload, so it belongs to [_message].
  Upload? _upload;
  String? _message;
}

/// A document from this device, or something the Library already has.
class AttachedText extends Attachment {
  AttachedText(SourceFile this.file);
  AttachedText.saved(SavedSource this._saved) : file = null;

  final SourceFile? file;
  SavedSource? _saved;
  String get title => _saved?.title ?? file!.title;
}

/// Gets one attachment ready, on this device. Null when the learner changed
/// their mind. Throws a [PictureFailure] or a [LibraryFailure].
typedef Reading = Future<Attachment?> Function();

/// One place attachments can come from. [take] lets the learner choose, and
/// gives what there is to read.
class AttachmentSource {
  const AttachmentSource({
    required this.label,
    required this.icon,
    required this.take,
  });

  /// Gives one picture at a time.
  AttachmentSource.picture({
    required this.label,
    required this.icon,
    required Future<Uint8List?> Function() take,
  }) : take = (() async => [pictureOf(take)]);

  final String label;
  final IconData icon;
  final Future<List<Reading>> Function() take;
}

Reading pictureOf(Future<Uint8List?> Function() take) => () async {
  final bytes = await take();
  return bytes == null ? null : AttachedPicture(bytes);
};

/// What a message takes along, as the server names it, and as it will show.
typedef Handover = ({
  List<String> pictures,
  List<String> materials,
  Added added,
});

/// Everything that goes along with the next message.
class Attachments extends ChangeNotifier {
  Attachments({required this.sources, this.pasted, List<Attachment>? held})
    : _items = [...?held];

  /// The most in one message.
  static const most = 10;

  final List<AttachmentSource> sources;

  /// The picture on the clipboard, or null when there is none.
  final Future<Uint8List?> Function()? pasted;

  final List<Attachment> _items;
  List<Attachment> get items => List.unmodifiable(_items);
  bool get held => _items.isNotEmpty;

  int _open = 0;

  /// Something is being chosen or read.
  bool get reading => _open > 0;

  /// The one on its way to the server.
  Attachment? get sending => _sending;
  Attachment? _sending;

  final _errors = <String>{};
  String? get error => _errors.isEmpty ? null : _errors.join('\n');

  /// Counts up when the draft moves on, so a late choice is left out.
  int _round = 0;
  bool _gone = false;

  Future<void> take(AttachmentSource source) => _read(source.take);

  Future<void> paste() => _read(() async => [pictureOf(pasted!)]);

  /// Reads what was dropped, one after the other. What cannot be read does not
  /// hold up the rest.
  Future<void> readAll(List<Reading> readings) => _read(() async => readings);

  Future<void> _read(Future<List<Reading>> Function() choose) async {
    final round = _round;
    bool over() => _gone || round != _round;
    if (_open++ == 0) _errors.clear();
    notifyListeners();
    try {
      for (final read in await choose()) {
        if (over()) return;
        if (_items.length >= most) throw PictureFailure.crowded;
        try {
          final item = await read();
          if (over()) return;
          if (item != null) _items.add(item);
        } on LibraryFailure catch (reason) {
          _errors.add(reason.message);
        } on PictureFailure catch (reason) {
          _errors.add(reason.message);
        }
        if (over()) return;
        notifyListeners();
      }
    } on PictureFailure catch (reason) {
      _errors.add(reason.message);
    } finally {
      if (!over()) {
        _open--;
        notifyListeners();
      }
    }
  }

  /// Adds something that is ready, once.
  void add(SavedSource source) {
    _errors.clear();
    if (_items.length >= most) {
      _errors.add(PictureFailure.crowded.message);
    } else if (!_items.whereType<AttachedText>().any(
      (text) => text._saved?.id == source.id,
    )) {
      _items.add(AttachedText.saved(source));
    }
    notifyListeners();
  }

  void remove(Attachment item) {
    _errors.clear();
    _items.remove(item);
    notifyListeners();
  }

  /// Hands everything over, to send it with [text]. Trying the same message
  /// again hands over nothing twice.
  Future<Handover> upload(
    String text, {
    required Future<Upload> Function(Uint8List bytes) picture,
    required Future<SavedSource> Function(SourceFile file, String key) document,
  }) async {
    final going = items;
    final texts = <SavedSource>[], pictures = <Upload>[];
    final message = [text, for (final item in going) item.key].join('\n');
    try {
      for (final item in going) {
        item._sentWith = text;
        _sending = item;
        notifyListeners();
        switch (item) {
          case AttachedText():
            texts.add(item._saved ??= await document(item.file!, item.key));
          case AttachedPicture():
            if (item._upload == null || item._message != message) {
              item._upload = await picture(item.bytes);
              item._message = message;
            }
            pictures.add(item._upload!);
        }
      }
    } finally {
      _sending = null;
      if (!_gone) notifyListeners();
    }
    return (
      pictures: [for (final upload in pictures) upload.name],
      materials: [for (final source in texts) source.id],
      added: Added(
        pictures: [for (final upload in pictures) upload.url],
        texts: [for (final source in texts) source.title],
      ),
    );
  }

  /// The server no longer has the pictures. The next [upload] starts over.
  void forgetPictures() {
    for (final picture in _items.whereType<AttachedPicture>()) {
      picture._upload = null;
    }
  }

  /// The Library no longer has one of these, or the lesson takes no more of
  /// them. A document from this device can be handed over again.
  void forgetTexts() {
    _items.removeWhere((item) => item is AttachedText && item.file == null);
    for (final text in _items.whereType<AttachedText>()) {
      text._saved = null;
    }
    notifyListeners();
  }

  /// The message arrived with everything that was sent along. What was added
  /// since stays for the next one.
  void delivered() {
    final before = _items.length;
    _items.removeWhere((item) => item._sentWith != null);
    if (_items.length == before) return;
    _errors.clear();
    notifyListeners();
  }

  /// Clears what turns out to be sent, in one of [shown], and returns the
  /// words it went with.
  String? settle(Iterable<Added> shown) {
    final urls = {for (final added in shown) ...added.pictures};
    for (final picture in _items.whereType<AttachedPicture>()) {
      if (urls.contains(picture._upload?.url)) {
        final words = picture._sentWith;
        delivered();
        return words;
      }
    }
    return null;
  }

  void clear() {
    _round++;
    if (!held && !reading && _errors.isEmpty) return;
    _items.clear();
    _errors.clear();
    _open = 0;
    notifyListeners();
  }

  @override
  void dispose() {
    _gone = true;
    super.dispose();
  }
}
