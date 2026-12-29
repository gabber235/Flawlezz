/// The learner's own study materials: the shelf they are kept on, reading one,
/// and adding one.
library;

import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'escape_back.dart';
import 'home_palette.dart';
import 'lesson_ink.dart';
import 'lesson_key.dart';
import 'library_art.dart';
import 'library_books.dart';
import 'library_page.dart';
import 'notebook_chrome.dart';
import 'observatory.dart';
import 'study.dart';

/// A source as listed, without its text. [characters] counts Unicode code
/// points, as every limit does.
typedef SavedSource = ({
  String id,
  String title,
  int characters,
  DateTime addedAt,
});

typedef SourceDraft = ({String title, String text});

/// What a long document is made of, for the learner to choose from.
enum DocumentUnit {
  page('Page'),
  slide('Slide'),

  /// A piece that the document itself doesn't know, so its number says nothing
  /// once the text is saved.
  part('Part');

  const DocumentUnit(this.title);
  final String title;
}

/// A file the learner picked, already turned into text on this device.
class SourceFile {
  SourceFile({required this.name, required String text})
    : pages = [text],
      unit = DocumentUnit.part,
      picture = null;

  /// A document with [pages], where a page of only pictures is empty.
  const SourceFile.paged({
    required this.name,
    required this.pages,
    this.unit = DocumentUnit.page,
    this.picture,
  });

  final String name;
  final List<String> pages;

  /// What each of the [pages] is to the learner.
  final DocumentUnit unit;

  /// Draws a page as it looks, as a JPEG. Null for a file without pages.
  final Future<Uint8List> Function(int page)? picture;

  String get text => between(0, pages.length - 1);

  /// The text from page [first] up to and including [last], both counted from
  /// zero. Pages and slides keep their number, so the tutor and the learner
  /// can find their way back to the document.
  String between(int first, int last) => pages.length == 1
      ? pages.single
      : [
          for (var i = first; i <= last; i++)
            if (pages[i].isNotEmpty)
              unit == DocumentUnit.part
                  ? pages[i]
                  : '## ${unit.title} ${i + 1}\n\n${pages[i]}',
        ].join('\n\n');
}

/// The most code points in a [title] and in a [text], the most [sources] in a
/// library, and the most code points in [total] over all their texts.
typedef SourceLimits = ({int title, int text, int sources, int total});

/// Why something in the library failed, in words for the learner.
class LibraryFailure implements Exception {
  const LibraryFailure(this.message);
  final String message;

  @override
  String toString() => 'LibraryFailure: $message';
}

class LibraryStage extends StatefulWidget {
  const LibraryStage({
    super.key,
    required this.sources,
    required this.payment,
    required this.back,
    required this.retry,
    required this.read,
    required this.pick,
    required this.save,
    required this.delete,
    this.study,
    this.add,
    this.limits = const (title: 120, text: 40000, sources: 100, total: 1000000),
    this.error,
    this.open,
    this.draft,
    this.attach = false,
    this.ask,
    this.dropped,
    this.showPage,
    this.launchKeys,
  }) : assert((study == null) != (add == null));

  /// The key of each lesson that was asked for, by source and question. The
  /// owner keeps them, so a retry after coming back here is still a retry.
  final Map<(String, String), String>? launchKeys;

  /// Null while they load, or when loading failed with [error]. Going back to
  /// null drops whatever the learner had open, including an unsaved draft.
  final List<SavedSource>? sources;
  final String? error;

  /// Who pays for a lesson started here.
  final String payment;
  final VoidCallback back, retry;

  // Each of these throws a [LibraryFailure] when it did not happen.

  final Future<String> Function(SavedSource source) read;

  /// Returns null when the learner picks nothing.
  final Future<SourceFile?> Function() pick;

  /// Reads the file that the learner dropped last. Each drop is a new function.
  final Future<SourceFile> Function()? dropped;

  /// Adds a page of a document to the learner's message as a picture, and
  /// leaves the library.
  final ValueChanged<Uint8List>? showPage;

  /// Saves a draft and returns its row. On success [sources] already holds it.
  /// Trying again with the same draft passes the same key, so a save whose
  /// response was lost is not made twice.
  final Future<SavedSource> Function(SourceDraft draft, String key) save;

  /// On success [sources] no longer holds it.
  final Future<void> Function(SavedSource source) delete;

  /// Starts a lesson on a source, then leaves this screen, which stays locked
  /// meanwhile. `ask` is what the learner wants from it, and empty when the
  /// tutor should open the lesson. The key works as it does for [save].
  final Future<void> Function(SavedSource source, String key, String ask)?
  study;

  /// Gives a source to the lesson this was opened from, in place of [study].
  final ValueChanged<SavedSource>? add;
  final SourceLimits limits;

  /// The source to start on.
  final SavedSource? open;

  /// The draft to start with: for review when it can be saved, and otherwise
  /// in the editor.
  final SourceDraft? draft;

  /// Whether the learner came from the tutor's composer to pick something, to
  /// study or to [add]. The shelf then offers a file or pasted text directly, and [back]
  /// returns to the tutor. Saving and starting stay separate, explicit steps.
  final bool attach;

  /// What the learner was already writing to the tutor. It starts as their
  /// first message about a source, and changes made here stay in it.
  final TextEditingController? ask;

  @override
  State<LibraryStage> createState() => _LibraryStageState();
}

/// A file's name without its extension.
/// A name such as "My OpenAI key" in the middle of a sentence.
String _inside(String name) =>
    name.isEmpty ? name : name[0].toLowerCase() + name.substring(1);

String _stem(String name) => name.replaceFirst(RegExp(r'\.[^.]+$'), '').trim();

/// Text as the backend stores it, so a review shows what will be saved: plain
/// line ends, no control characters, and no space around it.
String _plain(String text) => text
    .replaceAll(RegExp(r'\r\n?|\f'), '\n')
    .replaceAll(RegExp(r'(?![\n\t])\p{Cc}', unicode: true), '')
    .trim();

sealed class _View {}

class _Shelf extends _View {}

class _Reading extends _View {
  _Reading(this.source, [this.text]);
  final SavedSource source;
  String? text, error;
}

class _Writing extends _View {}

/// A document that is too long for one material: which pages to keep.
class _Paging extends _View {
  _Paging(this.file, this.from, this.limit) {
    var total = 0;
    for (var i = 0; i < file.pages.length; i++) {
      // A page's own text, with the gap that sets it apart from the next one.
      final own = file.between(i, i).runes.length;
      _before.add(total);
      total += own == 0 ? 0 : own + 2;
    }
    _before.add(total);
    first = file.pages.indexWhere((page) => page.isNotEmpty);
    last = first;
    while (last < file.pages.length - 1 && _fits(first, last + 1)) {
      last++;
    }
  }
  final SourceFile file;

  /// Where the learner was, and where back leads.
  final _View from;
  final int limit;
  late int first, last;

  /// How much text comes before each page, so a long book is counted once and
  /// not again for every page the slider passes.
  final _before = <int>[];

  String get text => file.between(first, last);

  /// The code points in [text].
  int get length => _length(first, last);
  int _length(int first, int last) =>
      max(0, _before[last + 1] - _before[first] - 2);
  bool _fits(int first, int last) => _length(first, last) <= limit;

  /// Moves one end. The other end follows when the pages would no longer fit.
  void begin(int page) {
    first = page.clamp(0, file.pages.length - 1);
    last = max(first, last);
    while (last > first && !_fits(first, last)) {
      last--;
    }
  }

  void end(int page) {
    last = page.clamp(0, file.pages.length - 1);
    first = min(first, last);
    while (first < last && !_fits(first, last)) {
      first++;
    }
  }
}

/// The pages of a document as they look, to show one to the tutor.
class _Showing extends _View {
  _Showing(this.file, this.from, [this.page = 0]);
  final SourceFile file;

  /// Where the learner was, and where back leads.
  final _View from;
  int page;

  final _drawn = <int, Uint8List>{};
  bool drawing = false;

  /// The last page that was drawn, without bytes when that failed. It stays
  /// until the next one is ready.
  ({int page, Uint8List? bytes})? seen;
  bool get settled => seen?.page == page;

  Future<Uint8List> draw(int page) async {
    final bytes = _drawn[page] ??= await file.picture!(page);
    // Only pages close by, or a long scan would fill the memory.
    _drawn.removeWhere((other, _) => (other - page).abs() > 4);
    return bytes;
  }
}

class _Reviewing extends _View {
  _Reviewing(this.draft);
  final SourceDraft draft;
}

/// A question the learner answers on the page before something is lost.
sealed class _Confirm {}

class _Delete extends _Confirm {}

class _Discard extends _Confirm {}

class _Replace extends _Confirm {
  _Replace(this.file);
  final SourceFile file;
}

/// The cover of a material that has no book of its own yet.
const _unbound = Color(0xff6f5cab);

enum _Work { saving, deleting, starting }

class _LibraryStageState extends State<LibraryStage> {
  static const _unknown =
      'That didn’t work. Check your connection, then try again.';

  final messenger = GlobalKey<ScaffoldMessengerState>();
  final asked = GlobalKey();
  final title = TextEditingController(), text = TextEditingController();
  final titleFocus = FocusNode(), textFocus = FocusNode();
  late final ask = widget.ask ?? TextEditingController();
  final _random = Random.secure();

  _View view = _Shelf();
  _Confirm? confirm;
  _Work? work;
  bool picking = false, arrived = false;
  String? problem, titleError, textError;

  /// The title a file gave, which the next file may replace.
  String? fileTitle;

  /// The document that the text came from, and the text as it was then.
  ({SourceFile file, String text})? origin;
  ({SourceDraft draft, String key})? attempt;

  final places = PageStorageBucket();

  /// What the learner was asking about each source, and about which one now.
  final questions = <String, String>{};
  String? asking;
  late final lessonKeys = widget.launchKeys ?? {};
  ({SavedSource source, int index})? leaving;

  /// The drop that was last taken in, or refused.
  Future<SourceFile> Function()? landed;

  bool get dirty => title.text.trim().isNotEmpty || text.text.trim().isNotEmpty;

  SourceDraft get draft => (
    title: _plain(title.text).replaceAll(RegExp(r'\s+'), ' '),
    text: _plain(text.text),
  );

  @override
  void initState() {
    super.initState();
    if (widget.open case final source?) {
      _show(source);
    } else if (widget.draft case final draft?) {
      title.text = draft.title;
      text.text = draft.text;
      view = _Writing();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (arrived) return;
    arrived = true;
    final given = draft;
    if (view is _Writing && _problems(given) == (title: null, text: null)) {
      view = _Reviewing(given);
    }
    _land();
  }

  @override
  void didUpdateWidget(LibraryStage old) {
    super.didUpdateWidget(old);
    if (old.sources != null && widget.sources == null) {
      view = _Shelf();
      work = null;
      leaving = null;
      _forget();
    }
    _land();
  }

  bool get _full => (widget.sources?.length ?? 0) >= widget.limits.sources;

  /// Takes in a dropped file, once the library shows what it has room for.
  void _land() {
    final file = widget.dropped;
    if (file == null || file == landed || widget.sources == null) return;
    landed = file;
    if (picking || work != null) return;
    // It starts a new text, or offers to replace the one being written.
    view = dirty ? _Writing() : _Shelf();
    _calm();
    // A full shelf says so by itself.
    if (!_full) _take(file);
  }

  @override
  void dispose() {
    title.dispose();
    text.dispose();
    if (widget.ask == null) ask.dispose();
    titleFocus.dispose();
    textFocus.dispose();
    super.dispose();
  }

  String _key() =>
      base64Url.encode(List.generate(18, (_) => _random.nextInt(256)));

  /// Drops the draft and everything said about it.
  void _forget() {
    title.clear();
    text.clear();
    fileTitle = attempt = origin = null;
    _calm();
  }

  void _calm() {
    confirm = null;
    problem = titleError = textError = null;
  }

  void _go(_View next) {
    FocusScope.of(context).unfocus();
    setState(() {
      view = next;
      if (next is! _Shelf) leaving = null;
      _calm();
    });
  }

  void _say(String words) => messenger.currentState
    ?..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(words)));

  void _ask(_Confirm question) {
    FocusScope.of(context).unfocus();
    setState(() {
      confirm = question;
      problem = null;
    });
    _reveal();
  }

  /// Brings a question or a problem into view once it is on the page.
  void _reveal() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final context = asked.currentContext;
    if (context == null || !context.mounted) return;
    Scrollable.ensureVisible(
      context,
      alignment: .4,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 260),
    );
  });

  void _back() {
    if (work != null) return;
    if (confirm != null) {
      setState(() => confirm = null);
      return;
    }
    switch (view) {
      case _Shelf():
        widget.back();
      case _Reading():
        _go(_Shelf());
      case _Reviewing():
        _go(_Writing());
      case _Paging(:final from) || _Showing(:final from):
        _go(from);
      case _Writing() when dirty:
        _ask(_Discard());
      case _Writing():
        _leaveEditor();
    }
  }

  void _leaveEditor() {
    _forget();
    _go(_Shelf());
  }

  /// Runs [action] unless something else is under way. Returns whether it
  /// succeeded while its page was still open.
  Future<bool> _do(_Work kind, Future<void> Function() action) async {
    if (work != null) return false;
    final page = view;
    FocusScope.of(context).unfocus();
    setState(() {
      work = kind;
      problem = null;
    });
    final failure = await _failure(action);
    if (!mounted || view != page) return false;
    setState(() {
      // A started lesson takes over from this screen.
      if (failure != null || kind != _Work.starting) work = null;
      problem = failure;
    });
    if (failure != null) _reveal();
    return failure == null;
  }

  static Future<String?> _failure(Future<void> Function() action) async {
    try {
      await action();
      return null;
    } on LibraryFailure catch (failure) {
      return failure.message;
    } on Exception {
      return _unknown;
    }
  }

  // Reading

  void _show(SavedSource source, [String? known]) {
    final page = _Reading(source, known);
    view = page;
    // A question about one source is not about the next. It waits there for
    // when the learner comes back to it.
    if (widget.ask == null) {
      if (asking case final before?) questions[before] = ask.text;
      ask.text = questions[asking = source.id] ?? '';
    }
    leaving = null;
    if (known == null) _read(page);
  }

  Future<void> _read(_Reading page) async {
    page.error = null;
    String? found;
    final failure = await _failure(
      () async => found = await widget.read(page.source),
    );
    // The learner may have opened another source since.
    if (!mounted || view != page) return;
    setState(() {
      page.text = found;
      page.error = failure;
    });
  }

  void _study(SavedSource source) {
    final words = ask.text.trim();
    // The same request again is a retry. With other words it is a new lesson.
    final key = lessonKeys.putIfAbsent((source.id, words), _key);
    _do(_Work.starting, () => widget.study!(source, key, words));
  }

  Future<void> _deleteSource(SavedSource source) async {
    final index = widget.sources?.indexWhere((row) => row.id == source.id);
    if (!await _do(_Work.deleting, () => widget.delete(source))) return;
    if (!mounted) return;
    if (index != null &&
        index >= 0 &&
        !MediaQuery.disableAnimationsOf(context)) {
      leaving = (source: source, index: index);
    }
    _go(_Shelf());
    _say('Deleted from your library.');
  }

  // Adding

  String _number(int value) =>
      MaterialLocalizations.of(context).formatDecimal(value);

  String? _titleProblem(String title) {
    final length = title.runes.length, limit = widget.limits.title;
    if (title.isEmpty) return 'Give it a title, so you can find it later.';
    if (length > limit) {
      return 'Use at most $limit characters. This has $length.';
    }
    return null;
  }

  String? _textProblem(String text) {
    if (text.trim().isEmpty) return 'Paste some text, or choose a file.';
    final length = text.runes.length;
    if (length > widget.limits.text) return _tooLong('This', length);
    final kept = (widget.sources ?? const []).fold(
      0,
      (sum, source) => sum + source.characters,
    );
    final room = widget.limits.total - kept;
    if (length > room) {
      return 'Your library has room for ${_number(max(0, room))} more characters. This has ${_number(length)}. Delete something you no longer need first.';
    }
    return null;
  }

  String _tooLong(String what, int length) =>
      '$what has ${_number(length)} characters. The limit is ${_number(widget.limits.text)}, so split it into parts.';

  ({String? title, String? text}) _problems(SourceDraft draft) =>
      (title: _titleProblem(draft.title), text: _textProblem(draft.text));

  void _review() {
    if (work != null || picking) return;
    final draft = this.draft;
    final wrong = _problems(draft);
    if (wrong == (title: null, text: null)) {
      _go(_Reviewing(draft));
      return;
    }
    setState(() {
      // A file chosen from the shelf may still need a title or more room.
      if (view is! _Writing) view = _Writing();
      _calm();
      titleError = wrong.title;
      textError = wrong.text;
    });
    (wrong.title != null ? titleFocus : textFocus).requestFocus();
  }

  Future<void> _pick() => _take(widget.pick);

  Future<void> _take(Future<SourceFile?> Function() from) async {
    if (picking || work != null) return;
    final page = view;
    setState(() {
      picking = true;
      _calm();
    });
    SourceFile? file;
    final failure = await _failure(() async => file = await from());
    if (!mounted) return;
    setState(() => picking = false);
    // The learner may have left the editor while the file dialog was open.
    if (view != page) return;
    if (failure != null) {
      setState(() => problem = failure);
      _reveal();
    } else if (file case final picked?) {
      _receive(
        SourceFile.paged(
          name: picked.name,
          pages: picked.pages.map(_plain).toList(),
          unit: picked.unit,
          picture: picked.picture,
        ),
      );
    }
  }

  void _receive(SourceFile file) {
    final scan = file.picture != null && file.pages.every((p) => p.isEmpty);
    if (scan && _canShow(file)) return _open(_Showing(file, view));
    final length = file.text.runes.length;
    if (length > widget.limits.text && file.pages.length > 1) {
      return _go(_Paging(file, view, widget.limits.text));
    }
    final reason = scan
        ? 'We couldn’t find any text in this PDF. Choose a PDF with text you can select, or add a picture of one page to a message in Home or a lesson.'
        : file.text.trim().isEmpty
        ? '${file.name} is empty. Choose another file.'
        : length > widget.limits.text
        ? _tooLong(file.name, length)
        : null;
    if (reason != null) {
      setState(() => problem = reason);
      _reveal();
    } else if (text.text.trim().isNotEmpty) {
      _ask(_Replace(file));
    } else {
      _fill(file);
    }
  }

  /// Whether a page of [file] can go to the tutor without losing words that
  /// the learner typed here.
  bool _canShow(SourceFile? file) =>
      widget.showPage != null &&
      file?.picture != null &&
      (!dirty ||
          text.text == origin?.text &&
              (title.text == fileTitle || title.text.trim().isEmpty));

  void _open(_Showing page) {
    _go(page);
    _turn(page, page.page);
  }

  /// Turns to a page. Drawing takes a moment, so a learner who slides past
  /// pages only waits for the one they stop at.
  Future<void> _turn(_Showing page, int to) async {
    setState(() => page.page = to);
    if (page.drawing) return;
    page.drawing = true;
    while (mounted && view == page && !page.settled) {
      final at = page.page;
      ({int page, Uint8List? bytes}) next;
      try {
        next = (page: at, bytes: await page.draw(at));
      } on Exception {
        next = (page: at, bytes: null);
      }
      if (!mounted) return;
      setState(() => page.seen = next);
    }
    page.drawing = false;
  }

  void _fill(SourceFile file) {
    if (title.text.trim().isEmpty || title.text == fileTitle) {
      final name = _stem(file.name);
      title.text = fileTitle = String.fromCharCodes(
        name.runes.take(widget.limits.title),
      );
    }
    text.text = file.text;
    // Chosen pages still belong to the document they were chosen from.
    final document = switch (view) {
      _Paging(file: final whole) => whole,
      _ => file,
    };
    origin = (file: document, text: file.text);
    _review();
  }

  Future<void> _save(SourceDraft draft) async {
    if (attempt?.draft != draft) attempt = (draft: draft, key: _key());
    late final SavedSource saved;
    final done = await _do(
      _Work.saving,
      () async => saved = await widget.save(draft, attempt!.key),
    );
    if (!done || !mounted) return;
    setState(() {
      _forget();
      _show(saved, draft.text);
    });
    _say('Saved to your library.');
  }

  // Layout

  @override
  Widget build(BuildContext context) {
    final s = Study.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _back();
      },
      child: ScaffoldMessenger(
        key: messenger,
        child: Theme(
          data: _theme(s),
          child: Scaffold(
            backgroundColor: s.paper,
            // The sky stays still here, as it does behind a lesson.
            body: TutorSky(
              reading: true,
              child: DefaultTextStyle.merge(
                style: TextStyle(color: s.ink, fontSize: 17, height: 1.42),
                child: LayoutBuilder(builder: _layout),
              ),
            ),
          ),
        ),
      ),
    );
  }

  ThemeData _theme(Study s) {
    return s
        .onSky(Theme.of(context))
        .copyWith(
          textSelectionTheme: TextSelectionThemeData(
            cursorColor: s.action,
            selectionColor: s.lavender.withValues(alpha: .3),
            selectionHandleColor: s.action,
          ),
        );
  }

  /// What a page is about beside its paper when there is room, and above it
  /// otherwise.
  Widget _layout(BuildContext context, BoxConstraints box) {
    final s = Study.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final wide = box.maxWidth >= 900 * scale;
    final (about, paper) = switch (view) {
      _Shelf() => _shelf(s, wide),
      final _Reading page => _reader(s, page, wide),
      _Writing() => _editor(s, wide, box.maxHeight, scale),
      final _Paging page => _pager(s, page, wide),
      final _Reviewing page => _reviewer(s, page.draft, wide),
      final _Showing page => _shower(s, page, wide),
    };
    // The tutor's picker leads back to the tutor, so it keeps its own way out.
    final root = view is _Shelf && !widget.attach;
    final side = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!root)
          Padding(
            padding: EdgeInsets.only(bottom: wide ? 22 : 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: s.ink,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    onPressed: work == null ? _back : null,
                    icon: const Icon(Icons.arrow_back_rounded),
                    label: Text(switch (view) {
                      _Shelf() => widget.attach ? 'Tutor' : 'Home',
                      _Reading() ||
                      _Writing() ||
                      _Paging(from: _Shelf()) ||
                      _Showing(from: _Shelf() || _Reading()) => 'Library',
                      _Showing(from: _Paging()) => 'Back to pages',
                      _Showing(from: _Reviewing()) => 'Back to review',
                      _Paging() || _Showing() => 'Back to editing',
                      _Reviewing() => 'Edit',
                    }),
                  ),
                ),
                if (!wide && view is _Reading && confirm is! _Delete)
                  IconButton(
                    tooltip: 'Delete text',
                    color: s.secondary,
                    onPressed: work == null ? () => _ask(_Delete()) : null,
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
              ],
            ),
          ),
        ...about,
      ],
    );
    final page = ObjectKey(view);
    final inset = box.maxWidth >= 600 ? 30.0 : 8.0;
    final content = PageStorage(
      bucket: places,
      child: PageArrival(
        key: page,
        child: _columns(box, wide, side, paper, shelf: view is _Shelf),
      ),
    );
    if (!root) {
      return EscapeBack(back: work == null ? _back : null, child: content);
    }
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: inset,
            vertical: box.maxHeight < 460 ? 0 : 6,
          ),
          child: NotebookBar(back: widget.back, section: 'Library'),
        ),
        Expanded(child: content),
      ],
    );
  }

  Widget _columns(
    BoxConstraints box,
    bool wide,
    Widget side,
    Widget paper, {
    required bool shelf,
  }) {
    // The shelf opens again where the learner left it.
    Key? place(String part) => shelf ? PageStorageKey(part) : null;
    if (!wide) {
      final inset = box.maxWidth >= 600 ? 40.0 : 18.0;
      return SingleChildScrollView(
        key: place('shelf'),
        padding: EdgeInsets.fromLTRB(inset, 10, inset, 40),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [side, const SizedBox(height: 26), paper],
            ),
          ),
        ),
      );
    }
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1180),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 4,
              child: SingleChildScrollView(
                key: place('side'),
                primary: false,
                padding: const EdgeInsets.fromLTRB(40, 10, 28, 40),
                child: side,
              ),
            ),
            Expanded(
              flex: 7,
              child: SingleChildScrollView(
                key: place('texts'),
                primary: true,
                padding: const EdgeInsets.fromLTRB(20, 40, 40, 48),
                child: paper,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heading(Study s, String words, double size) => Semantics(
    header: true,
    // Large already: scaled further, one word no longer fits a phone's line.
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.35,
      child: Text(
        words,
        // A long title is set smaller, so it leaves room for the page.
        style: s.title(words.length > 48 ? size * .74 : size),
      ),
    ),
  );

  Widget _quiet(Study s, String words) =>
      Text(words, style: TextStyle(color: s.secondary, fontSize: 16));

  Widget _notice(Study s, String words) => Semantics(
    liveRegion: true,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: s.blush,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: s.rim),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline_rounded, size: 22, color: s.ink),
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                words,
                style: TextStyle(color: s.ink, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _keys(List<Widget> keys) => Wrap(
    spacing: 12,
    runSpacing: 8,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: keys,
  );

  /// What went wrong with the last thing the learner did on this page.
  List<Widget> _trouble(Study s) => [
    if (problem case final words?)
      Padding(
        key: asked,
        padding: const EdgeInsets.only(bottom: 16),
        child: _notice(s, words),
      ),
  ];

  Widget _question(
    Study s, {
    required String ask,
    required String detail,
    required String yes,
    required VoidCallback? onYes,
    required String no,
  }) => Container(
    key: problem == null ? asked : null,
    padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
    decoration: BoxDecoration(
      color: s.panel,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: s.rim),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          liveRegion: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(ask, style: s.title(21)),
              const SizedBox(height: 4),
              _quiet(s, detail),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _keys([
          LessonKey(label: yes, onPressed: onYes),
          TextButton(
            onPressed: work == null
                ? () => setState(() {
                    confirm = null;
                    problem = null;
                  })
                : null,
            child: Text(no),
          ),
        ]),
      ],
    ),
  );

  (List<Widget>, Widget) _shelf(Study s, bool wide) {
    final sources = widget.sources;
    final full = _full;
    final about = [
      _heading(
        s,
        widget.attach ? 'Choose a text' : 'Your texts',
        wide ? 44 : 33,
      ),
      if (sources != null) ...[
        const SizedBox(height: 10),
        Text(switch ((widget.attach, sources.isEmpty)) {
          (true, true) when widget.add != null =>
            'Choose a file or paste text. Check and save the text before you add it to your message.',
          (true, false) when widget.add != null =>
            'Open a text to review it before adding it to your message.',
          (true, true) =>
            'Choose a file or paste text. Check and save the text before you start a lesson.',
          (true, false) => 'Choose a file, paste text or open a saved text.',
          (false, true) => 'Add a file or paste text to get started.',
          (false, false) => 'Choose a text to read or study with your tutor.',
        }, style: TextStyle(color: s.secondary)),
        const SizedBox(height: 20),
        ..._trouble(s),
        if (widget.attach)
          _keys([
            _fileKey(enabled: !full, tone: KeyTone.accent),
            LessonKey(
              label: 'Paste text',
              icon: Icons.content_paste_rounded,
              onPressed: full || picking ? null : () => _go(_Writing()),
            ),
          ])
        else
          LessonKey(
            label: 'Add text',
            icon: Icons.add_rounded,
            tone: KeyTone.accent,
            onPressed: full ? null : () => _go(_Writing()),
          ),
        if (full) ...[
          const SizedBox(height: 12),
          _quiet(
            s,
            'Your Library is full. You can keep up to ${widget.limits.sources} texts. Delete one to add another.',
          ),
        ],
      ],
    ];
    if (sources == null) {
      return (
        about,
        widget.error == null
            ? const WaitingShelf()
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _waiting(s, widget.error, widget.retry),
                  const SizedBox(height: 30),
                  const BookPile(sources: [], onOpen: null),
                ],
              ),
      );
    }
    return (
      about,
      BookPile(
        sources: sources,
        leaving: leaving,
        left: () => setState(() => leaving = null),
        onOpen: (source) {
          if (view is! _Shelf) return;
          setState(() {
            _calm();
            _show(source);
          });
        },
      ),
    );
  }

  Widget _fileKey({bool enabled = true, KeyTone tone = KeyTone.quiet}) =>
      LessonKey(
        label: picking ? 'Choosing…' : 'Choose a file',
        icon: Icons.description_outlined,
        tone: tone,
        onPressed: enabled && !picking ? _pick : null,
      );

  /// Something is loading, or failed to with [error].
  Widget _waiting(Study s, String? error, VoidCallback retry) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (error != null) ...[
        _notice(s, error),
        const SizedBox(height: 16),
        LessonKey(label: 'Try again', tone: KeyTone.accent, onPressed: retry),
      ] else
        Semantics(
          liveRegion: true,
          label: 'Loading',
          child: const WritingPencil(width: 120),
        ),
    ],
  );

  (List<Widget>, Widget) _reader(Study s, _Reading page, bool wide) {
    final source = page.source;
    final idle = work == null;
    final day = MaterialLocalizations.of(
      context,
    ).formatShortDate(source.addedAt.toLocal());
    return (
      [
        if (wide) ...[_Cover(Cloth.of(source.id)), const SizedBox(height: 26)],
        _heading(s, source.title, wide ? 38 : 30),
        const SizedBox(height: 10),
        _quiet(s, '${readingTime(source.characters)}. Added $day.'),
        const SizedBox(height: 22),
        ..._trouble(s),
        if (confirm is _Delete)
          _question(
            s,
            ask: 'Delete this text?',
            detail:
                'You can’t undo this. Existing lessons keep a copy. Lesson logs may also contain some or all of the text.',
            yes: work == _Work.deleting ? 'Deleting…' : 'Delete text',
            onYes: idle ? () => _deleteSource(source) : null,
            no: 'Keep it',
          )
        else ...[
          if (widget.add case final add?) ...[
            LessonKey(
              label: 'Add to message',
              icon: Icons.add_rounded,
              tone: KeyTone.accent,
              onPressed: idle && page.text != null ? () => add(source) : null,
            ),
            const SizedBox(height: 8),
            _quiet(s, 'Once sent, the tutor uses this text in this lesson.'),
          ] else ...[
            TextField(
              controller: ask,
              readOnly: !idle,
              minLines: 1,
              maxLines: 5,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              style: TextStyle(color: s.ink, fontSize: 17, height: 1.4),
              decoration:
                  _field(
                    s,
                    'Message to your tutor (optional)',
                    null,
                    'Ask a question or say what you’d like to focus on.',
                  ).copyWith(
                    // On one line, also on a phone.
                    helperStyle: TextStyle(color: s.secondary, fontSize: 14),
                  ),
            ),
            const SizedBox(height: 16),
            LessonKey(
              label: work == _Work.starting ? 'Starting…' : 'Start lesson',
              icon: Icons.play_arrow_rounded,
              tone: KeyTone.accent,
              onPressed: idle && page.text != null
                  ? () => _study(source)
                  : null,
            ),
            const SizedBox(height: 8),
            _quiet(s, 'Uses ${_inside(widget.payment)}.'),
          ],
          // On a narrow screen this is a key in the bar above.
          if (wide) ...[
            const SizedBox(height: 14),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: s.secondary,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              onPressed: idle ? () => _ask(_Delete()) : null,
              icon: const Icon(Icons.delete_outline_rounded),
              label: const Text('Delete text'),
            ),
          ],
        ],
      ],
      OpenPage(
        cover: Cloth.of(source.id).face,
        child: switch (page.text) {
          final words? => SourceText(words),
          null => _waiting(
            s,
            page.error,
            () => setState(() {
              _read(page);
            }),
          ),
        },
      ),
    );
  }

  (List<Widget>, Widget) _editor(
    Study s,
    bool wide,
    double height,
    double scale,
  ) {
    const size = 18.0, leading = 1.42;
    // The field scrolls by itself, so the key under it stays within reach.
    final lines = (height * .5 / (size * leading * scale)).floor().clamp(3, 18);
    final style = TextStyle(color: s.ink, fontSize: size, height: leading);
    return (
      [
        const AddingSteps(step: 0),
        const SizedBox(height: 18),
        _heading(s, 'Add text', wide ? 44 : 33),
        const SizedBox(height: 10),
        Text(
          'Paste text or choose a file. Only the text is saved.',
          style: TextStyle(color: s.secondary),
        ),
        const SizedBox(height: 20),
        ..._trouble(s),
        switch (confirm) {
          _Discard() => _question(
            s,
            ask: 'Discard this text?',
            detail: 'You haven’t saved it.',
            yes: 'Discard',
            onYes: _leaveEditor,
            no: 'Keep editing',
          ),
          _Replace(:final file) => _replaceQuestion(s, file),
          _ => _fileKey(),
        },
      ],
      OpenPage(
        cover: _unbound,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: title,
              focusNode: titleFocus,
              minLines: 1,
              maxLines: 3,
              textInputAction: TextInputAction.next,
              enableIMEPersonalizedLearning: false,
              textCapitalization: TextCapitalization.sentences,
              inputFormatters: [
                FilteringTextInputFormatter.singleLineFormatter,
              ],
              onSubmitted: (_) => textFocus.requestFocus(),
              onChanged: (_) {
                if (titleError != null) setState(() => titleError = null);
              },
              style: style.copyWith(fontWeight: FontWeight.w700),
              decoration: _field(s, 'Title', titleError),
            ),
            const SizedBox(height: 18),
            ValueListenableBuilder(
              valueListenable: text,
              builder: (_, value, _) => TextField(
                controller: text,
                focusNode: textFocus,
                minLines: min(lines, 8),
                maxLines: lines,
                keyboardType: TextInputType.multiline,
                enableIMEPersonalizedLearning: false,
                onChanged: (_) {
                  if (textError != null) setState(() => textError = null);
                },
                style: style,
                decoration: _field(
                  s,
                  'Text',
                  textError,
                  '${_number(value.text.runes.length)} of ${_number(widget.limits.text)} characters',
                ),
              ),
            ),
            const SizedBox(height: 18),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: LessonKey(
                label: 'Check text',
                tone: KeyTone.accent,
                onPressed: picking ? null : _review,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _replaceQuestion(Study s, SourceFile file) => _question(
    s,
    ask: 'Replace your text?',
    detail: 'The text from ${file.name} takes the place of yours.',
    yes: 'Replace text',
    onYes: () {
      setState(_calm);
      _fill(file);
    },
    no: 'Keep my text',
  );

  (List<Widget>, Widget) _pager(Study s, _Paging page, bool wide) {
    final pages = page.file.pages;
    final part = page.file.unit.title, unit = part.toLowerCase();
    final ending = RegExp(r'\.[^.]+$').stringMatch(page.file.name) ?? '';
    final (:first, :last) = (first: page.first, last: page.last);
    final length = page.length;
    final fits = length <= page.limit;
    // Other pages make a question about the earlier choice pointless.
    void change(VoidCallback move) => setState(() {
      confirm = null;
      move();
    });
    Widget end(String name, int at, ValueChanged<int> move) => Row(
      children: [
        Expanded(child: Text(name)),
        IconButton(
          tooltip: 'Move ${name.toLowerCase()} back one $unit',
          onPressed: at == 0 ? null : () => change(() => move(at - 1)),
          icon: const Icon(Icons.remove_rounded),
        ),
        SizedBox(
          width: MediaQuery.textScalerOf(context).scale(44),
          child: Text(
            '${at + 1}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        IconButton(
          tooltip: 'Move ${name.toLowerCase()} forward one $unit',
          onPressed: at == pages.length - 1
              ? null
              : () => change(() => move(at + 1)),
          icon: const Icon(Icons.add_rounded),
        ),
      ],
    );
    Widget glimpse(int at) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$part ${at + 1}', style: s.title(22)),
        const SizedBox(height: 8),
        Text(
          pages[at].isEmpty ? 'No text on this $unit.' : pages[at],
          maxLines: first == last ? 22 : 9,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: pages[at].isEmpty ? s.secondary : s.ink,
            fontSize: 17,
            height: 1.5,
          ),
        ),
      ],
    );
    return (
      [
        const AddingSteps(step: 0),
        const SizedBox(height: 18),
        _heading(s, 'Choose ${unit}s', wide ? 44 : 33),
        const SizedBox(height: 10),
        Text(
          '${page.file.name} is too long to save in one piece. Choose part of it to save now. You can add more ${unit}s later.',
          style: TextStyle(color: s.secondary),
        ),
        const SizedBox(height: 16),
        SliderTheme(
          data: _slider(s),
          child: RangeSlider(
            values: RangeValues(first.toDouble(), last.toDouble()),
            max: pages.length - 1,
            divisions: pages.length - 1,
            semanticFormatterCallback: (value) => switch (value.round()) {
              final at when at == first && at == last =>
                'First and last $unit, ${at + 1}',
              final at when at == first => 'First $unit, ${at + 1}',
              final at when at == last => 'Last $unit, ${at + 1}',
              final at => '$part ${at + 1}',
            },
            onChanged: (values) => change(() {
              if (values.start.round() != page.first) {
                page.begin(values.start.round());
              } else if (values.end.round() != page.last) {
                page.end(values.end.round());
              }
            }),
          ),
        ),
        end('First $unit', first, page.begin),
        end('Last $unit', last, page.end),
        const SizedBox(height: 10),
        Semantics(
          liveRegion: true,
          child: _quiet(
            s,
            fits
                ? '${_number(length)} of ${_number(page.limit)} characters'
                : '$part ${first + 1} is too long (${_number(length)} characters). Choose another $unit or paste the part you need.',
          ),
        ),
        const SizedBox(height: 18),
        if (confirm case _Replace(:final file))
          _replaceQuestion(s, file)
        else
          LessonKey(
            label: first == last
                ? 'Use $unit ${first + 1}'
                : 'Use ${unit}s ${first + 1} to ${last + 1}',
            tone: KeyTone.accent,
            onPressed: fits && length > 0
                ? () => _receive(
                    SourceFile(
                      name: first == last
                          ? '${_stem(page.file.name)}, $unit ${first + 1}$ending'
                          : '${_stem(page.file.name)}, ${unit}s ${first + 1} to ${last + 1}$ending',
                      text: page.text,
                    ),
                  )
                : null,
          ),
        ..._pictureKey(page.file, page, page.first),
      ],
      OpenPage(
        cover: _unbound,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            glimpse(first),
            if (last > first) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 22),
                child: Divider(height: 1, color: s.rim),
              ),
              glimpse(last),
            ],
          ],
        ),
      ),
    );
  }

  /// A diagram or a formula says more as a picture than as text.
  List<Widget> _pictureKey(SourceFile? file, _View from, int page) => [
    if (_canShow(file)) ...[
      const SizedBox(height: 10),
      TextButton.icon(
        style: TextButton.styleFrom(
          foregroundColor: Study.of(context).action,
          padding: const EdgeInsets.symmetric(horizontal: 8),
        ),
        onPressed: () => _open(_Showing(file!, from, page)),
        icon: const Icon(Icons.image_outlined, size: 21),
        label: const Text('Use a page as a picture'),
      ),
    ],
  ];

  SliderThemeData _slider(Study s) => SliderThemeData(
    activeTrackColor: s.action,
    inactiveTrackColor: s.rim,
    thumbColor: s.action,
    overlayColor: s.action.withValues(alpha: .12),
    // A mark for each page is only noise in a long document.
    activeTickMarkColor: Colors.transparent,
    inactiveTickMarkColor: Colors.transparent,
  );

  (List<Widget>, Widget) _shower(Study s, _Showing page, bool wide) {
    final count = page.file.pages.length, at = page.page;
    final seen = page.seen, ready = page.settled && seen?.bytes != null;
    final scan = page.file.pages.every((text) => text.isEmpty);
    final back = at == 0 ? null : () => _turn(page, at - 1);
    final on = at == count - 1 ? null : () => _turn(page, at + 1);
    return (
      [
        _heading(s, 'Choose one page', wide ? 44 : 33),
        const SizedBox(height: 10),
        Text(
          scan
              ? '${page.file.name} has no selectable text. You can add one page as a picture without saving it to your Library.'
              : 'Choose a page from ${page.file.name} to show a diagram or formula as a picture. Nothing is saved to your Library.',
          style: TextStyle(color: s.secondary),
        ),
        const SizedBox(height: 16),
        if (count > 1) ...[
          Row(
            children: [
              IconButton(
                tooltip: 'Previous page',
                onPressed: back,
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Text(
                  'Page ${at + 1} of $count',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: 'Next page',
                onPressed: on,
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          if (count > 5)
            SliderTheme(
              data: _slider(s),
              child: Slider(
                value: at.toDouble(),
                max: count - 1,
                divisions: count - 1,
                semanticFormatterCallback: (value) =>
                    'Page ${value.round() + 1}',
                onChanged: (value) {
                  if (value.round() != at) _turn(page, value.round());
                },
              ),
            ),
          const SizedBox(height: 14),
        ],
        LessonKey(
          label: 'Add page ${at + 1} to message',
          icon: Icons.add_rounded,
          tone: KeyTone.accent,
          onPressed: ready ? () => widget.showPage!(seen!.bytes!) : null,
        ),
      ],
      CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.arrowLeft): ?back,
          const SingleActivator(LogicalKeyboardKey.arrowRight): ?on,
        },
        child: Focus(
          autofocus: true,
          child: page.settled && !ready
              ? _notice(s, 'Can’t show this page. Try another page.')
              : _Sheet(
                  bytes: seen?.bytes,
                  label: 'Page ${at + 1} of ${page.file.name}',
                  fresh: ready,
                ),
        ),
      ),
    );
  }

  InputDecoration _field(Study s, String label, String? error, [String? help]) {
    final wrong = Theme.of(context).colorScheme.error;
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: color, width: width),
    );
    return InputDecoration(
      labelText: label,
      alignLabelWithHint: true,
      labelStyle: TextStyle(color: s.secondary),
      floatingLabelStyle: TextStyle(color: error == null ? s.action : wrong),
      helperText: help,
      helperMaxLines: 2,
      helperStyle: TextStyle(color: s.secondary, fontSize: 15),
      errorText: error,
      errorMaxLines: 6,
      errorStyle: TextStyle(color: wrong, fontSize: 15),
      filled: true,
      fillColor: Color.lerp(s.panel, s.lavender, .06),
      enabledBorder: border(s.secondary.withValues(alpha: .5), 1.5),
      focusedBorder: border(s.action, 2),
      errorBorder: border(wrong, 1.5),
      focusedErrorBorder: border(wrong, 2),
    );
  }

  (List<Widget>, Widget) _reviewer(Study s, SourceDraft draft, bool wide) {
    final idle = work == null;
    return (
      [
        AddingSteps(step: work == _Work.saving ? 2 : 1),
        const SizedBox(height: 18),
        _heading(s, draft.title, wide ? 38 : 30),
        const SizedBox(height: 10),
        _quiet(s, '${readingTime(draft.text.runes.length)}. Not saved yet.'),
        const SizedBox(height: 16),
        Text(
          widget.add == null
              ? 'Check the text before saving. During the lesson, the AI service receives the full text with every message.'
              : 'Check the text before saving. Once you send it, the AI service receives the full text with every message.',
        ),
        const SizedBox(height: 20),
        ..._trouble(s),
        _keys([
          LessonKey(
            label: work == _Work.saving ? 'Saving…' : 'Save to library',
            tone: KeyTone.accent,
            onPressed: idle ? () => _save(draft) : null,
          ),
        ]),
        if (idle) ..._pictureKey(origin?.file, view, 0),
      ],
      OpenPage(cover: _unbound, child: SourceText(draft.text)),
    );
  }
}

/// A page as it looks, lying on the desk. The one before it stays, faded, until
/// the next is [fresh].
class _Sheet extends StatelessWidget {
  const _Sheet({required this.bytes, required this.label, required this.fresh});
  final Uint8List? bytes;
  final String label;
  final bool fresh;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(6),
      boxShadow: const [
        BoxShadow(
          color: Color(0x40120c22),
          blurRadius: 18,
          offset: Offset(0, 8),
        ),
      ],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: switch (bytes) {
        null => const AspectRatio(
          aspectRatio: 1 / 1.414,
          child: Center(child: WritingPencil(width: 120)),
        ),
        final bytes => AnimatedOpacity(
          opacity: fresh ? 1 : .35,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 160),
          child: Image.memory(
            bytes,
            width: double.infinity,
            fit: BoxFit.fitWidth,
            gaplessPlayback: true,
            semanticLabel: label,
            excludeFromSemantics: !fresh,
          ),
        ),
      },
    ),
  );
}

/// The front of a book, with the book of stars printed on its cloth.
class _Cover extends StatelessWidget {
  const _Cover(this.cloth);
  final Cloth cloth;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: 118,
      height: 156,
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.horizontal(
          left: Radius.circular(5),
          right: Radius.circular(13),
        ),
        gradient: LinearGradient(
          stops: const [0, .09, .1, .13, 1],
          colors: [
            Color.lerp(cloth.face, Colors.black, .12)!,
            Color.lerp(cloth.face, Colors.black, .12)!,
            Color.lerp(cloth.face, Colors.black, .34)!,
            cloth.face,
            Color.lerp(cloth.face, Colors.white, .1)!,
          ],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x4d120c22),
            blurRadius: 20,
            offset: Offset(0, 9),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(28, 50, 17, 58),
      child: BookStars(color: cloth.print),
    ),
  );
}
