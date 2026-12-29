import 'package:material_ui/material_ui.dart';

import 'connection.dart';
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
    this.loading = false,
    this.error,
  });

  final List<RecentLesson> lessons;
  final VoidCallback? back, more;
  final ValueChanged<RecentLesson>? resume;

  /// Deletes a lesson for good and returns whether that happened, or null when
  /// the learner has to sign in first. On success [lessons] no longer holds it.
  final Future<bool?> Function(RecentLesson lesson)? delete;
  final bool loading;
  final String? error;

  @override
  State<LessonHistory> createState() => _LessonHistoryState();
}

class _LessonHistoryState extends State<LessonHistory> {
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
    if (index > widget.lessons.length) {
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
                  'Your first page is waiting',
                  style: s.title(26),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                Text(
                  'Start a lesson from Home. You can pick it up here whenever you like.',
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
    final row = widget.lessons[index - 1];
    return _LessonRow(
      key: ValueKey(row.threadId),
      lesson: row,
      latest: index == 1,
      firstOlder: index == 2,
      last: index == widget.lessons.length,
      resume: widget.resume == null
          ? null
          : (card) {
              SettingOff.at(card);
              widget.resume!(row);
            },
      delete: widget.delete == null ? null : () => _delete(row),
    );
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
    final route = _asking = DialogRoute<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) =>
          _DeleteLesson(() async => widget.delete?.call(lesson)),
    );
    final gone = await Navigator.of(context, rootNavigator: true).push(route);
    _asking = null;
    if (gone == true && mounted) {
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
                    itemCount: widget.lessons.length + 2,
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

class _LessonRow extends StatelessWidget {
  const _LessonRow({
    super.key,
    required this.lesson,
    required this.latest,
    required this.firstOlder,
    required this.last,
    required this.resume,
    required this.delete,
  });
  final RecentLesson lesson;
  final VoidCallback? delete;
  final bool latest, firstOlder, last;
  final ValueChanged<BuildContext>? resume;

  @override
  Widget build(BuildContext context) {
    final s = Study.of(context);
    final date = lesson.lastActivityAt.toLocal();
    final dates = MaterialLocalizations.of(context);
    final now = DateTime.now();
    final day = DateUtils.isSameDay(now, date)
        ? 'Today'
        : DateUtils.isSameDay(DateTime(now.year, now.month, now.day - 1), date)
        ? 'Yesterday'
        : dates.formatShortDate(date);
    final time = TimeOfDay.fromDateTime(date).format(context);
    final title = lesson.preview?.trim() ?? '';
    final still = MediaQuery.disableAnimationsOf(context);
    final more = delete == null
        ? null
        : StudyMenu(
            choices: [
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
        if (firstOlder)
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
                  top: Radius.circular(firstOlder ? 20 : 0),
                  bottom: Radius.circular(last ? 20 : 0),
                ),
          color: latest
              ? s.panel
              : Color.lerp(s.panel, s.paper, .24)!.withValues(alpha: .93),
          child: Column(
            children: [
              if (!latest && !firstOlder)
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
                          Text('$day  $time', style: meta),
                          Text(paymentLabel(lesson.provider), style: meta),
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
                  'You can’t undo this. The conversation, drawings and pictures are deleted from your account. Memory and Library texts stay unchanged. Saved model logs may still contain excerpts.',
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
