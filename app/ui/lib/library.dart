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
import 'source.dart';
import 'study.dart';

export 'source.dart';

/// The most code points in a [title] and in a [text], the most [sources] in a
/// library, and the most code points in [total] over all their texts.
typedef SourceLimits = ({int title, int text, int sources, int total});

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
    required this.keep,
    required this.delete,
    this.study,
    this.add,
    this.limits = const (title: 120, text: 40000, sources: 100, total: 1000000),
    this.error,
    this.open,
    this.draft,
    this.dropped = const [],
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

  /// Lets the learner choose files. Returns nothing when they choose none.
  final Future<List<ReadSource>> Function() pick;

  /// The files that the learner dropped last. Each drop is a new list.
  final List<ReadSource> dropped;

  /// Keeps a whole document and returns its row, like [save].
  final Future<SavedSource> Function(SourceFile file, String key) keep;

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

  /// Gives sources to the message this was opened from, in place of [study].
  /// [back] then returns to the tutor.
  final ValueChanged<List<SavedSource>>? add;
  final SourceLimits limits;

  /// The source to start on.
  final SavedSource? open;

  /// The draft to start with, in the editor.
  final SourceDraft? draft;

  @override
  State<LibraryStage> createState() => _LibraryStageState();
}

/// A name such as "My OpenAI key" in the middle of a sentence.
String _inside(String name) =>
    name.isEmpty ? name : name[0].toLowerCase() + name.substring(1);

/// Text as the backend stores it, so the limits count what will be saved: plain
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

/// A question the learner answers on the page before something is lost.
sealed class _Confirm {}

class _Delete extends _Confirm {}

class _Discard extends _Confirm {}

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
  final ask = TextEditingController();
  final _random = Random.secure();

  _View view = _Shelf();
  _Confirm? confirm;
  _Work? work;
  bool picking = false;
  String? problem, titleError, textError;

  ({SourceDraft draft, String key})? attempt;

  final places = PageStorageBucket();

  /// What the learner was asking about each source, and about which one now.
  final questions = <String, String>{};
  String? asking;
  late final lessonKeys = widget.launchKeys ?? {};
  ({SavedSource source, int index})? leaving;

  /// The drop that was last taken in, or refused.
  List<ReadSource> landed = const [];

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

  /// Takes in dropped files, once the library shows what it has room for.
  void _land() {
    final files = widget.dropped;
    if (files.isEmpty || files == landed || widget.sources == null) return;
    landed = files;
    // A text being written stays as it is.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _take(() async => files);
    });
  }

  @override
  void dispose() {
    title.dispose();
    text.dispose();
    ask.dispose();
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
    attempt = null;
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
    if (asking case final before?) questions[before] = ask.text;
    ask.text = questions[asking = source.id] ?? '';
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
    _say('Deleted from your Library.');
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
    if (text.trim().isEmpty) return 'Paste some text first.';
    final length = text.runes.length;
    if (length > widget.limits.text) {
      return 'This text has ${_number(length)} characters. The limit is ${_number(widget.limits.text)}. Save it as a file and add that instead.';
    }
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

  ({String? title, String? text}) _problems(SourceDraft draft) =>
      (title: _titleProblem(draft.title), text: _textProblem(draft.text));

  void _check() {
    if (work != null || picking) return;
    final draft = this.draft;
    final wrong = _problems(draft);
    if (wrong == (title: null, text: null)) {
      _save(draft);
      return;
    }
    setState(() {
      _calm();
      titleError = wrong.title;
      textError = wrong.text;
    });
    (wrong.title != null ? titleFocus : textFocus).requestFocus();
  }

  /// Keeps every chosen file, one after the other. One that cannot be read or
  /// kept says so, and the others go on.
  Future<void> _take(Future<List<ReadSource>> Function() choose) async {
    if (picking || work != null) return;
    setState(() {
      picking = true;
      _calm();
    });
    final kept = <SavedSource>[];
    final wrong = <String>{};
    final failure = await _failure(() async {
      for (final read in await choose()) {
        final failure = await _failure(() async {
          final file = await read();
          kept.add(await widget.keep(file, _key()));
        });
        if (failure != null) wrong.add(failure);
        if (!mounted) return;
      }
    });
    if (!mounted) return;
    setState(() {
      picking = false;
      if (failure != null) wrong.add(failure);
      if (wrong.isNotEmpty) problem = wrong.join('\n');
    });
    if (wrong.isNotEmpty) _reveal();
    if (kept.isEmpty) return;
    if (widget.add case final add? when wrong.isEmpty) return add(kept);
    _say(
      kept.length == 1
          ? 'Saved to your Library.'
          : '${kept.length} files saved to your Library.',
    );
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
    _say('Saved to your Library.');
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
    };
    // The tutor's picker leads back to the tutor, so it keeps its own way out.
    final root = view is _Shelf && widget.add == null;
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
                      _Shelf() => 'Tutor',
                      _Reading() || _Writing() => 'Library',
                    }),
                  ),
                ),
                if (!wide && view is _Reading && confirm is! _Delete)
                  IconButton(
                    tooltip: 'Delete document',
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
    final adding = widget.add != null;
    final about = [
      _heading(
        s,
        adding ? 'Choose a document' : 'Your documents',
        wide ? 44 : 33,
      ),
      if (sources != null) ...[
        const SizedBox(height: 10),
        Text(switch ((adding, sources.isEmpty)) {
          (true, _) => 'Open a document to add it to your message.',
          (false, true) =>
            'Add a file or paste text to get started. You can also drop files into a chat with your tutor.',
          (false, false) =>
            'Your tutor can read anything here when you ask about it.',
        }, style: TextStyle(color: s.secondary)),
        const SizedBox(height: 20),
        ..._trouble(s),
        _keys([
          LessonKey(
            label: picking ? 'Adding…' : 'Add files',
            icon: Icons.add_rounded,
            tone: KeyTone.accent,
            onPressed: full || picking ? null : () => _take(widget.pick),
          ),
          LessonKey(
            label: 'Paste text',
            icon: Icons.content_paste_rounded,
            onPressed: full || picking ? null : () => _go(_Writing()),
          ),
        ]),
        if (full) ...[
          const SizedBox(height: 12),
          _quiet(
            s,
            'Your Library is full. You can keep up to ${widget.limits.sources} documents. Delete one to add another.',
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
        _quiet(
          s,
          source.characters == 0
              ? 'Scanned pages. Added $day.'
              : '${readingTime(source.characters)}. Added $day.',
        ),
        const SizedBox(height: 22),
        ..._trouble(s),
        if (confirm is _Delete)
          _question(
            s,
            ask: 'Delete this document?',
            detail:
                'You can’t undo this. Your tutor will no longer be able to read this document. Parts you’ve discussed in a lesson will stay in that lesson.',
            yes: work == _Work.deleting ? 'Deleting…' : 'Delete document',
            onYes: idle ? () => _deleteSource(source) : null,
            no: 'Keep it',
          )
        else ...[
          if (widget.add case final add?) ...[
            LessonKey(
              label: 'Add to message',
              icon: Icons.add_rounded,
              tone: KeyTone.accent,
              onPressed: idle && page.text != null ? () => add([source]) : null,
            ),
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
              label: const Text('Delete document'),
            ),
          ],
        ],
      ],
      OpenPage(
        cover: Cloth.of(source.id).face,
        child: switch (page.text) {
          '' => _quiet(
            s,
            'These pages are pictures, so there’s no text to show. Your tutor can still look at them.',
          ),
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
        _heading(s, 'Paste text', wide ? 44 : 33),
        const SizedBox(height: 10),
        Text(
          'In a lesson about this text, the AI service receives the full text with every message.',
          style: TextStyle(color: s.secondary),
        ),
        const SizedBox(height: 20),
        ..._trouble(s),
        if (confirm is _Discard)
          _question(
            s,
            ask: 'Discard this text?',
            detail: 'You haven’t saved it.',
            yes: 'Discard',
            onYes: _leaveEditor,
            no: 'Keep editing',
          ),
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
                label: work == _Work.saving ? 'Saving…' : 'Save to library',
                tone: KeyTone.accent,
                onPressed: picking || work != null ? null : _check,
              ),
            ),
          ],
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
