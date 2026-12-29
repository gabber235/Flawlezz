import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'home_palette.dart';
import 'lesson_illustration.dart';
import 'notebook_chrome.dart';
import 'observatory.dart';
import 'passage.dart';
import 'study.dart';
import 'study_menu.dart';

typedef RecentLesson = ({
  String threadId,
  String provider,
  DateTime lastActivityAt,
  String? preview,
  bool finished,
});

class LessonHistory extends StatefulWidget {
  const LessonHistory({
    super.key,
    required this.lessons,
    required this.back,
    required this.resume,
    required this.more,
    this.delete,
    this.rename,
    this.search,
    this.loading = false,
    this.error,
  });

  final List<RecentLesson> lessons;
  final VoidCallback? back, more;
  final ValueChanged<RecentLesson>? resume;

  /// Deletes a lesson for good and returns whether that happened, or null when
  /// the learner has to sign in first. On success [lessons] no longer holds it.
  final Future<bool?> Function(RecentLesson lesson)? delete;

  /// Gives a lesson another name and returns whether that happened, or null
  /// like [delete]. On success [lessons] holds the new name.
  final Future<bool?> Function(RecentLesson lesson, String name)? rename;

  /// Looks through the names of all lessons, best match first. Returns null
  /// when that failed.
  final Future<List<RecentLesson>?> Function(String words)? search;
  final bool loading;
  final String? error;

  @override
  State<LessonHistory> createState() => _LessonHistoryState();
}

class _LessonHistoryState extends State<LessonHistory> {
  final _words = TextEditingController();
  Timer? _typing;

  /// What the learner looked for last, and what was found. Null while it is on
  /// its way.
  String _sought = '';
  List<RecentLesson>? _found;
  bool _failed = false;

  /// Counts requests, so only the newest one is shown.
  int _round = 0;
  bool _looking = false;

  bool get _searching => _sought.isNotEmpty;

  /// A few lessons are faster to look over than to search.
  bool get _searchable =>
      widget.search != null &&
      // Without a connection there is nothing to look through.
      (_searching || widget.error == null || widget.lessons.isNotEmpty) &&
      (_searching || widget.lessons.length > 4 || widget.more != null);

  @override
  void dispose() {
    _typing?.cancel();
    _words.dispose();
    super.dispose();
  }

  void _seek(String typed) {
    final words = typed.trim();
    if (words == _sought) return;
    _typing?.cancel();
    _round++;
    setState(() {
      _sought = words;
      _failed = _looking = false;
      // The last results stay until the next are here. That there were none
      // says nothing about the new words.
      if (words.isEmpty || (_found?.isEmpty ?? false)) _found = null;
    });
    if (words.isEmpty) return;
    _typing = Timer(const Duration(milliseconds: 220), _look);
  }

  Future<void> _look() async {
    final round = ++_round;
    _looking = true;
    if (_failed) setState(() => _failed = false);
    final found = await widget.search!(_sought);
    if (!mounted || round != _round) return;
    _looking = false;
    setState(() {
      _found = found;
      _failed = found == null;
    });
  }

  void _clear() {
    _words.clear();
    _seek('');
  }

  Widget _item(BuildContext context, int index) {
    final s = Study.of(context);
    if (index == 0) {
      return Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 24),
        child: Semantics(
          header: true,
          child: Text(
            'Recent lessons',
            style: s.title(MediaQuery.sizeOf(context).width > 570 ? 44 : 33),
          ),
        ),
      );
    }
    if (_searchable && index == 1) return _field(s);
    index -= _searchable ? 1 : 0;
    final lessons = _shown;
    if (_searching && index > lessons.length) return _outcome(s);
    if (index > lessons.length) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(
          children: [
            if (widget.loading)
              LinearProgressIndicator(
                color: s.lavender,
                backgroundColor: s.rim,
                semanticsLabel: 'Loading lessons',
              )
            else ...[
              if (widget.error != null)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    widget.error!,
                    style: TextStyle(color: s.ink, fontSize: 18),
                  ),
                )
              else if (widget.lessons.isEmpty && widget.more == null) ...[
                SizedBox(
                  width: 168,
                  height: 135,
                  child: LessonIllustration(dark: s.dark),
                ),
                const SizedBox(height: 18),
                Text(
                  'No lessons yet',
                  style: s.title(26),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                Text(
                  'Start a lesson on Home. Come back here to continue it.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: s.secondary, fontSize: 17),
                ),
              ],
              if (widget.more != null)
                TextButton.icon(
                  onPressed: widget.more,
                  style: TextButton.styleFrom(foregroundColor: s.action),
                  icon: Icon(
                    widget.error == null
                        ? Icons.expand_more_rounded
                        : Icons.refresh_rounded,
                  ),
                  label: Text(
                    widget.error == null ? 'Show older lessons' : 'Try again',
                  ),
                ),
            ],
          ],
        ),
      );
    }
    final row = lessons[index - 1];
    return _LessonRow(
      key: ValueKey(row.threadId),
      lesson: row,
      place: _searching
          ? (index == 1 ? _Place.first : _Place.further)
          : switch (index) {
              1 => _Place.latest,
              2 => _Place.earlier,
              _ => _Place.further,
            },
      last: index == lessons.length,
      resume: widget.resume == null
          ? null
          : (card) {
              SettingOff.at(card);
              widget.resume!(row);
            },
      delete: widget.delete == null ? null : () => _delete(row),
      rename: widget.rename == null ? null : () => _rename(row),
    );
  }

  List<RecentLesson> get _shown =>
      _searching ? _found ?? const [] : widget.lessons;

  Widget _field(Study s) => Padding(
    padding: const EdgeInsets.only(bottom: 22),
    child: ListenableBuilder(
      listenable: _words,
      builder: (context, _) => TextField(
        controller: _words,
        onChanged: _seek,
        textInputAction: TextInputAction.search,
        enableIMEPersonalizedLearning: false,
        cursorColor: s.lavender,
        style: TextStyle(color: s.ink, fontSize: 17),
        decoration: InputDecoration(
          hintText: 'Search by lesson name',
          hintStyle: TextStyle(color: s.secondary),
          prefixIcon: Icon(Icons.search_rounded, color: s.secondary),
          suffixIcon: _words.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  onPressed: _clear,
                  color: s.secondary,
                  icon: const Icon(Icons.close_rounded),
                ),
          filled: true,
          fillColor: s.panel,
          enabledBorder: _edge(s.rim, 1.4),
          focusedBorder: _edge(s.lavender, 2),
        ),
      ),
    ),
  );

  /// Below the results, or in their place.
  Widget _outcome(Study s) {
    final words = _failed
        ? 'We couldn’t search your lessons. Try again.'
        : _found?.isEmpty ?? false
        ? 'No lessons found for “$_sought”.'
        : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          if (words != null)
            Semantics(
              liveRegion: true,
              child: Text(
                words,
                textAlign: TextAlign.center,
                style: TextStyle(color: s.ink, fontSize: 18),
              ),
            )
          else if (_found == null)
            LinearProgressIndicator(
              color: s.lavender,
              backgroundColor: s.rim,
              semanticsLabel: 'Loading lessons',
            ),
          if (_failed)
            TextButton.icon(
              onPressed: _look,
              style: TextButton.styleFrom(foregroundColor: s.action),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
            ),
        ],
      ),
    );
  }

  /// Puts what happened to a lesson in the results too.
  void _settle(RecentLesson lesson, RecentLesson? next) {
    if (!mounted) return;
    // What is on its way may still show the lesson as it was.
    if (_looking) _look();
    if (_found == null) return;
    setState(
      () => _found = [
        for (final row in _found!)
          if (row.threadId != lesson.threadId) row else ?next,
      ],
    );
  }

  Future<void> _rename(RecentLesson lesson) async {
    String? given;
    final done = await _ask(
      _NameLesson(lesson.preview?.trim() ?? '', (name) async {
        given = name;
        return widget.rename?.call(lesson, name);
      }),
    );
    if (done != true) return;
    _settle(lesson, (
      threadId: lesson.threadId,
      provider: lesson.provider,
      lastActivityAt: lesson.lastActivityAt,
      preview: given,
      finished: lesson.finished,
    ));
  }

  Future<bool?> _ask(Widget dialog) async {
    final route = _asking = DialogRoute<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => dialog,
    );
    final answer = await Navigator.of(context, rootNavigator: true).push(route);
    _asking = null;
    return answer;
  }

  /// The question on top, which goes when this page does: signing in again may
  /// take its place.
  DialogRoute<bool>? _asking;

  @override
  void deactivate() {
    if (_asking case final route? when route.isActive) {
      final navigator = route.navigator!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (route.isActive) navigator.removeRoute(route);
      });
    }
    super.deactivate();
  }

  Future<void> _delete(RecentLesson lesson) async {
    final gone = await _ask(
      _DeleteLesson(() async => widget.delete?.call(lesson)),
    );
    if (gone == true && mounted) {
      _settle(lesson, null);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Lesson deleted.')));
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) widget.back?.call();
    },
    child: Scaffold(
      backgroundColor: Study.of(context).paper,
      body: TutorSky(
        reading: true,
        drift: true,
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: MediaQuery.sizeOf(context).width >= 600 ? 30 : 8,
                vertical: 6,
              ),
              child: NotebookBar(back: widget.back, section: 'History'),
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 850),
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 48),
                    itemCount: _shown.length + (_searchable ? 3 : 2),
                    itemBuilder: _item,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

OutlineInputBorder _edge(Color color, double width) => OutlineInputBorder(
  borderRadius: BorderRadius.circular(18),
  borderSide: BorderSide(color: color, width: width),
);

/// Where a row stands: the [latest] lesson, the first of the [earlier] ones, or
/// the [first] of the search results.
enum _Place { latest, earlier, first, further }

class _LessonRow extends StatelessWidget {
  const _LessonRow({
    super.key,
    required this.lesson,
    required this.place,
    required this.last,
    required this.resume,
    required this.delete,
    required this.rename,
  });
  final RecentLesson lesson;
  final VoidCallback? delete, rename;
  final _Place place;
  final bool last;

  bool get latest => place == _Place.latest;

  /// Whether a rounded block of rows starts here.
  bool get top => place == _Place.earlier || place == _Place.first;
  final ValueChanged<BuildContext>? resume;

  @override
  Widget build(BuildContext context) {
    final s = Study.of(context);
    final date = lesson.lastActivityAt.toLocal();
    final when = _when(context, date, DateTime.now());
    final title = lesson.preview?.trim() ?? '';
    final still = MediaQuery.disableAnimationsOf(context);
    final more = delete == null && rename == null
        ? null
        : StudyMenu(
            choices: [
              if (rename != null)
                (
                  label: 'Rename lesson',
                  icon: Icons.edit_outlined,
                  go: resume == null ? null : rename,
                ),
              if (delete != null)
                (
                  label: 'Delete lesson',
                  icon: Icons.delete_outline_rounded,
                  go: resume == null ? null : delete,
                ),
            ],
            builder: (context, open) => IconButton(
              tooltip:
                  'More options for ${title.isEmpty ? 'Untitled lesson' : title}',
              onPressed: open,
              color: s.secondary,
              constraints: const BoxConstraints.tightFor(width: 48, height: 48),
              icon: const Icon(Icons.more_horiz_rounded),
            ),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (place == _Place.earlier)
          Padding(
            padding: const EdgeInsets.only(top: 30, bottom: 10),
            child: Semantics(
              header: true,
              child: Text('Earlier lessons', style: s.title(23)),
            ),
          ),
        Material(
          clipBehavior: Clip.antiAlias,
          borderRadius: latest
              ? BorderRadius.circular(24)
              : BorderRadius.vertical(
                  top: Radius.circular(top ? 20 : 0),
                  bottom: Radius.circular(last ? 20 : 0),
                ),
          color: latest
              ? s.panel
              : Color.lerp(s.panel, s.paper, .24)!.withValues(alpha: .93),
          child: Column(
            children: [
              if (!latest && !top)
                Divider(height: 1, color: s.rim, indent: 22, endIndent: 22),
              _withMenu(
                more,
                TextButton(
                  onPressed: resume == null ? null : () => resume!(context),
                  style:
                      TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        foregroundColor: s.ink,
                        overlayColor: s.lavender,
                        alignment: Alignment.centerLeft,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(latest ? 24 : 12),
                        ),
                      ).copyWith(
                        backgroundColor: WidgetStatePropertyAll(
                          Colors.transparent,
                        ),
                        side: WidgetStateProperty.resolveWith(
                          (states) => BorderSide(
                            color: states.contains(WidgetState.focused)
                                ? s.lavender
                                : latest
                                ? s.rim
                                : Colors.transparent,
                            width: 1.4,
                          ),
                        ),
                        foregroundBuilder: (_, states, child) {
                          final active =
                              states.contains(WidgetState.hovered) ||
                              states.contains(WidgetState.focused);
                          return AnimatedSlide(
                            offset: Offset(!still && active ? .006 : 0, 0),
                            duration: still
                                ? Duration.zero
                                : const Duration(milliseconds: 230),
                            curve: Curves.easeOutCubic,
                            child: child,
                          );
                        },
                      ),
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final width =
                          box.maxWidth *
                          16 /
                          MediaQuery.textScalerOf(context).scale(16);
                      final large = width >= 580;
                      final meta = TextStyle(
                        color: s.secondary,
                        fontWeight: FontWeight.w400,
                        fontSize: 15,
                        height: 1.35,
                      );
                      final details = Wrap(
                        spacing: 16,
                        runSpacing: 4,
                        children: [
                          Text(when, style: meta),
                          if (lesson.finished) Text('Finished', style: meta),
                        ],
                      );
                      final name = Text(
                        title.isEmpty ? 'Untitled lesson' : title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: s.title(latest ? (large ? 30 : 24) : 20),
                      );
                      if (!latest) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 17,
                            horizontal: 22,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    name,
                                    const SizedBox(height: 6),
                                    details,
                                  ],
                                ),
                              ),
                              if (more == null) ...[
                                const SizedBox(width: 8),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  color: s.lavender,
                                ),
                              ],
                            ],
                          ),
                        );
                      }
                      return Padding(
                        padding: EdgeInsets.all(large ? 26 : 18),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    // Clear of the menu in the corner.
                                    padding: EdgeInsetsDirectional.only(
                                      end: large ? 0 : 40,
                                    ),
                                    child: details,
                                  ),
                                  const SizedBox(height: 10),
                                  name,
                                  const SizedBox(height: 20),
                                  DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: resume == null ? s.rim : s.action,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 17,
                                        vertical: 12,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Flexible(
                                            child: Text(
                                              lesson.finished
                                                  ? 'Open lesson'
                                                  : 'Resume lesson',
                                              style: TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w700,
                                                color: resume == null
                                                    ? s.secondary
                                                    : s.onAction,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Icon(
                                            Icons.arrow_forward_rounded,
                                            size: 19,
                                            color: resume == null
                                                ? s.secondary
                                                : s.onAction,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (large) ...[
                              const SizedBox(width: 20),
                              SizedBox(
                                width: 192,
                                height: 150,
                                child: LessonIllustration(dark: s.dark),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// The menu has a place of its own, so pressing it never opens the lesson.
  Widget _withMenu(Widget? more, Widget row) => more == null
      ? row
      : latest
      ? Stack(
          children: [
            row,
            PositionedDirectional(top: 10, end: 10, child: more),
          ],
        )
      : Row(
          children: [
            Expanded(child: row),
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 10),
              child: more,
            ),
          ],
        );
}

class _NameLesson extends StatefulWidget {
  const _NameLesson(this.name, this.save);
  final String name;
  final Future<bool?> Function(String name) save;

  @override
  State<_NameLesson> createState() => _NameLessonState();
}

class _NameLessonState extends State<_NameLesson> {
  /// As the server counts, in code points.
  static const _limit = 120;

  late final name = TextEditingController(
    text: widget.name,
  )..selection = TextSelection(baseOffset: 0, extentOffset: widget.name.length);
  bool saving = false;
  String? problem;

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  String get _given => name.text.replaceAll(RegExp(r'\s+'), ' ').trim();

  Future<void> _save() async {
    final given = _given;
    if (saving || given.isEmpty) return;
    if (given == widget.name) return Navigator.pop(context, false);
    if (given.runes.length > _limit) {
      return setState(() => problem = 'Use $_limit characters or fewer.');
    }
    setState(() {
      saving = true;
      problem = null;
    });
    final done = await widget.save(given);
    if (!mounted) return;
    if (done != false) return Navigator.pop(context, done);
    setState(() {
      saving = false;
      problem = 'We couldn’t save the new name. Try again.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = Study.of(context);
    final wrong = Theme.of(context).colorScheme.error;
    return PopScope(
      canPop: !saving,
      child: AlertDialog(
        backgroundColor: s.panel,
        surfaceTintColor: Colors.transparent,
        title: Text('Rename lesson', style: s.title(24)),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            // Room for the label on the border of the field.
            padding: const EdgeInsets.only(top: 8),
            child: TextField(
              controller: name,
              autofocus: true,
              readOnly: saving,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              enableIMEPersonalizedLearning: false,
              onSubmitted: (_) => _save(),
              onChanged: (_) => setState(() => problem = null),
              cursorColor: s.lavender,
              style: TextStyle(color: s.ink, fontSize: 17),
              decoration: InputDecoration(
                labelText: 'Lesson name',
                labelStyle: TextStyle(color: s.secondary),
                floatingLabelStyle: TextStyle(
                  color: problem == null ? s.lavender : wrong,
                ),
                errorText: problem,
                errorMaxLines: 3,
                errorStyle: TextStyle(color: wrong, fontSize: 15),
                enabledBorder: _edge(s.secondary.withValues(alpha: .5), 1.5),
                focusedBorder: _edge(s.lavender, 2),
                errorBorder: _edge(wrong, 1.5),
                focusedErrorBorder: _edge(wrong, 2),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: s.ink),
            onPressed: saving ? null : () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: s.action,
              foregroundColor: s.onAction,
            ),
            onPressed: saving || _given.isEmpty ? null : _save,
            child: Text(saving ? 'Saving…' : 'Save'),
          ),
        ],
      ),
    );
  }
}

class _DeleteLesson extends StatefulWidget {
  const _DeleteLesson(this.delete);
  final Future<bool?> Function() delete;

  @override
  State<_DeleteLesson> createState() => _DeleteLessonState();
}

class _DeleteLessonState extends State<_DeleteLesson> {
  bool deleting = false, failed = false;

  Future<void> _delete() async {
    setState(() {
      deleting = true;
      failed = false;
    });
    final gone = await widget.delete();
    if (!mounted) return;
    if (gone != false) return Navigator.pop(context, gone);
    setState(() {
      deleting = false;
      failed = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = Study.of(context);
    final words = TextStyle(color: s.ink, fontSize: 16, height: 1.45);
    return PopScope(
      canPop: !deleting,
      child: AlertDialog(
        backgroundColor: s.panel,
        surfaceTintColor: Colors.transparent,
        title: Text('Delete this lesson?', style: s.title(24)),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'You can’t undo this. This deletes the conversation, drawings and pictures from your account. Your notes in Memory and texts in Library stay. Lesson logs may still contain parts of the conversation.',
                  style: words,
                ),
                if (failed) ...[
                  const SizedBox(height: 14),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      'We lost the connection. Check your connection and try deleting the lesson again.',
                      style: words.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: s.ink),
            onPressed: deleting ? null : () => Navigator.pop(context),
            child: const Text('Keep it'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: s.action,
              foregroundColor: s.onAction,
            ),
            onPressed: deleting ? null : _delete,
            child: Text(deleting ? 'Deleting…' : 'Delete lesson'),
          ),
        ],
      ),
    );
  }
}

/// When a lesson was last open, as precise as someone would say it.
String _when(BuildContext context, DateTime date, DateTime now) {
  final dates = MaterialLocalizations.of(context);
  final days = DateUtils.dateOnly(now).difference(DateUtils.dateOnly(date));
  // A day is an hour shorter or longer when the clock changes.
  return switch ((days.inHours / 24).round()) {
    0 => 'Today, ${TimeOfDay.fromDateTime(date).format(context)}',
    1 => 'Yesterday, ${TimeOfDay.fromDateTime(date).format(context)}',
    > 1 && < 7 => const [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ][date.weekday - 1],
    _ when date.year == now.year => dates.formatShortMonthDay(date),
    _ => dates.formatShortDate(date),
  };
}
