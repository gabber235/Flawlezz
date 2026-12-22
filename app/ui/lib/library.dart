/// The learner's own study materials: the shelf they are kept on, reading one,
/// and adding one.
library;

import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'lesson_ink.dart';
import 'lesson_key.dart';
import 'library_books.dart';
import 'library_page.dart';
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

/// A plain text or Markdown file the learner picked, already decoded.
typedef SourceFile = ({String name, String text});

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
    required this.study,
    this.limits = const (title: 120, text: 40000, sources: 100, total: 1000000),
    this.error,
    this.open,
    this.draft,
  });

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

  /// Saves a draft and returns its row. On success [sources] already holds it.
  /// Trying again with the same draft passes the same key, so a save whose
  /// response was lost is not made twice.
  final Future<SavedSource> Function(SourceDraft draft, String key) save;

  /// On success [sources] no longer holds it.
  final Future<void> Function(SavedSource source) delete;

  /// Starts a lesson on a source, then leaves this screen, which stays locked
  /// meanwhile. The key works as it does for [save].
  final Future<void> Function(SavedSource source, String key) study;
  final SourceLimits limits;

  /// The source to start on.
  final SavedSource? open;

  /// The draft to start with: for review when it can be saved, and otherwise
  /// in the editor.
  final SourceDraft? draft;

  @override
  State<LibraryStage> createState() => _LibraryStageState();
}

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

enum _Work { saving, deleting, starting }

class _LibraryStageState extends State<LibraryStage> {
  static const _unknown =
      'That didn’t work. Check your connection, then try again.';

  final messenger = GlobalKey<ScaffoldMessengerState>();
  final asked = GlobalKey();
  final title = TextEditingController(), text = TextEditingController();
  final titleFocus = FocusNode(), textFocus = FocusNode();
  final _random = Random.secure();

  _View view = _Shelf();
  _Confirm? confirm;
  _Work? work;
  bool picking = false, arrived = false;
  String? problem, titleError, textError;

  /// The title a file gave, which the next file may replace.
  String? fileTitle;
  ({SourceDraft draft, String key})? attempt;
  final lessonKeys = <String, String>{};
  ({SavedSource source, int index})? leaving;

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
  }

  @override
  void dispose() {
    title.dispose();
    text.dispose();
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
    fileTitle = attempt = null;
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

  void _study(SavedSource source) => _do(
    _Work.starting,
    () => widget.study(source, lessonKeys.putIfAbsent(source.id, _key)),
  );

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
      _calm();
      titleError = wrong.title;
      textError = wrong.text;
    });
    (wrong.title != null ? titleFocus : textFocus).requestFocus();
  }

  Future<void> _pick() async {
    if (picking || work != null) return;
    final page = view;
    setState(() {
      picking = true;
      _calm();
    });
    SourceFile? file;
    final failure = await _failure(() async => file = await widget.pick());
    if (!mounted) return;
    setState(() => picking = false);
    // The learner may have left the editor while the file dialog was open.
    if (view != page) return;
    if (failure != null) {
      setState(() => problem = failure);
      _reveal();
    } else if (file case final picked?) {
      _receive((name: picked.name, text: _plain(picked.text)));
    }
  }

  void _receive(SourceFile file) {
    final length = file.text.runes.length;
    final reason = file.text.trim().isEmpty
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

  void _fill(SourceFile file) {
    if (title.text.trim().isEmpty || title.text == fileTitle) {
      final name = file.name.replaceFirst(RegExp(r'\.[^.]+$'), '').trim();
      title.text = fileTitle = String.fromCharCodes(
        name.runes.take(widget.limits.title),
      );
    }
    text.text = file.text;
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
        child: Scaffold(
          backgroundColor: s.paper,
          body: DefaultTextStyle.merge(
            style: TextStyle(color: s.ink, fontSize: 17, height: 1.42),
            child: SafeArea(child: LayoutBuilder(builder: _layout)),
          ),
        ),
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
      final _Reviewing page => _reviewer(s, page.draft, wide),
    };
    final side = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(bottom: wide ? 22 : 12),
          child: TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: s.ink,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            onPressed: work == null ? _back : null,
            icon: const Icon(Icons.arrow_back_rounded),
            label: Text(switch (view) {
              _Shelf() => 'Home',
              _Reading() || _Writing() => 'Library',
              _Reviewing() => 'Edit',
            }),
          ),
        ),
        ...about,
      ],
    );
    final page = ObjectKey(view);
    if (!wide) {
      final inset = box.maxWidth >= 600 ? 40.0 : 18.0;
      return SingleChildScrollView(
        key: page,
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
      key: page,
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1180),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 4,
              child: SingleChildScrollView(
                primary: false,
                padding: const EdgeInsets.fromLTRB(40, 10, 28, 40),
                child: side,
              ),
            ),
            Expanded(
              flex: 7,
              child: SingleChildScrollView(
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
      Text(words, style: TextStyle(color: s.muted, fontSize: 16));

  Widget _notice(Study s, String words) => Semantics(
    liveRegion: true,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: s.blush,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Text(words, style: const TextStyle(fontWeight: FontWeight.w600)),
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
  }) => Column(
    key: problem == null ? asked : null,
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
  );

  (List<Widget>, Widget) _shelf(Study s, bool wide) {
    final sources = widget.sources;
    final full = (sources?.length ?? 0) >= widget.limits.sources;
    final about = [
      _heading(s, 'Your study materials', wide ? 44 : 33),
      if (sources != null) ...[
        const SizedBox(height: 10),
        Text(
          sources.isEmpty
              ? 'Nothing here yet. Add notes or a chapter to study with your tutor.'
              : 'Choose a text to read or study with your tutor.',
          style: TextStyle(color: s.muted),
        ),
        const SizedBox(height: 20),
        LessonKey(
          label: 'Add material',
          icon: Icons.add_rounded,
          tone: KeyTone.accent,
          onPressed: full ? null : () => _go(_Writing()),
        ),
        if (full) ...[
          const SizedBox(height: 12),
          _quiet(
            s,
            'Your library is full at ${widget.limits.sources} materials. Delete one to add another.',
          ),
        ],
      ],
    ];
    if (sources == null) {
      return (about, _waiting(s, widget.error, widget.retry));
    }
    return (
      about,
      BookPile(
        sources: sources,
        leaving: leaving,
        left: () => setState(() => leaving = null),
        onOpen: (source) {
          if (view is _Shelf) setState(() => _show(source));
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
        _heading(s, source.title, wide ? 38 : 30),
        const SizedBox(height: 10),
        _quiet(s, '${readingTime(source.characters)}. Added $day.'),
        const SizedBox(height: 22),
        ..._trouble(s),
        if (confirm is _Delete)
          _question(
            s,
            ask: 'Delete this material?',
            detail:
                'You can’t undo this. Existing lessons keep a copy. Saved logs may also contain the text, including excerpts.',
            yes: work == _Work.deleting ? 'Deleting…' : 'Delete material',
            onYes: idle ? () => _deleteSource(source) : null,
            no: 'Keep it',
          )
        else ...[
          LessonKey(
            label: work == _Work.starting ? 'Starting…' : 'Study this',
            icon: Icons.play_arrow_rounded,
            tone: KeyTone.accent,
            onPressed: idle && page.text != null ? () => _study(source) : null,
          ),
          const SizedBox(height: 8),
          _quiet(s, 'New lesson using ${widget.payment}.'),
          const SizedBox(height: 14),
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: s.muted,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            onPressed: idle ? () => _ask(_Delete()) : null,
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text('Delete material'),
          ),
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
        _heading(s, 'Add material', wide ? 44 : 33),
        const SizedBox(height: 10),
        Text(
          'Paste your text, or choose a plain text or Markdown file. You can check it before you save.',
          style: TextStyle(color: s.muted),
        ),
        const SizedBox(height: 20),
        ..._trouble(s),
        switch (confirm) {
          _Discard() => _question(
            s,
            ask: 'Discard this material?',
            detail: 'You haven’t saved it.',
            yes: 'Discard',
            onYes: _leaveEditor,
            no: 'Keep editing',
          ),
          _Replace(:final file) => _question(
            s,
            ask: 'Replace your text?',
            detail: 'The text from ${file.name} takes the place of yours.',
            yes: 'Replace text',
            onYes: () {
              setState(_calm);
              _fill(file);
            },
            no: 'Keep my text',
          ),
          _ => LessonKey(
            label: picking ? 'Choosing…' : 'Choose a file',
            icon: Icons.description_outlined,
            onPressed: picking ? null : _pick,
          ),
        },
      ],
      OpenPage(
        cover: s.accent,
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
                label: 'Review',
                tone: KeyTone.accent,
                onPressed: picking ? null : _review,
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
      labelStyle: TextStyle(color: s.muted),
      floatingLabelStyle: TextStyle(color: error == null ? s.accent : wrong),
      helperText: help,
      helperMaxLines: 2,
      helperStyle: TextStyle(color: s.muted, fontSize: 15),
      errorText: error,
      errorMaxLines: 6,
      errorStyle: TextStyle(color: wrong, fontSize: 15),
      filled: true,
      fillColor: s.paper,
      enabledBorder: border(s.muted.withValues(alpha: .5), 1.5),
      focusedBorder: border(s.accent, 2),
      errorBorder: border(wrong, 1.5),
      focusedErrorBorder: border(wrong, 2),
    );
  }

  (List<Widget>, Widget) _reviewer(Study s, SourceDraft draft, bool wide) {
    final idle = work == null;
    return (
      [
        _heading(s, draft.title, wide ? 38 : 30),
        const SizedBox(height: 10),
        _quiet(s, '${readingTime(draft.text.runes.length)}. Not saved yet.'),
        const SizedBox(height: 16),
        const Text(
          'Check the text before saving. When you start a lesson, your AI provider receives the full text with each turn.',
        ),
        const SizedBox(height: 20),
        ..._trouble(s),
        _keys([
          LessonKey(
            label: work == _Work.saving ? 'Saving…' : 'Save to library',
            tone: KeyTone.accent,
            onPressed: idle ? () => _save(draft) : null,
          ),
          TextButton(
            onPressed: idle ? () => _go(_Writing()) : null,
            child: const Text('Edit'),
          ),
        ]),
      ],
      OpenPage(cover: s.accent, child: SourceText(draft.text)),
    );
  }
}
