import 'package:material_ui/material_ui.dart';

import 'connection.dart';
import 'home_palette.dart';
import 'lesson_illustration.dart';
import 'notebook_chrome.dart';
import 'observatory.dart';
import 'passage.dart';
import 'study.dart';

typedef RecentLesson = ({
  String threadId,
  String provider,
  DateTime lastActivityAt,
  String? preview,
  bool finished,
});

class LessonHistory extends StatelessWidget {
  const LessonHistory({
    super.key,
    required this.lessons,
    required this.back,
    required this.resume,
    required this.more,
    this.loading = false,
    this.error,
  });

  final List<RecentLesson> lessons;
  final VoidCallback? back, more;
  final ValueChanged<RecentLesson>? resume;
  final bool loading;
  final String? error;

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
    if (index > lessons.length) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(
          children: [
            if (loading)
              LinearProgressIndicator(
                color: s.lavender,
                backgroundColor: s.rim,
                semanticsLabel: 'Loading lessons',
              )
            else ...[
              if (error != null)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    error!,
                    style: TextStyle(color: s.ink, fontSize: 18),
                  ),
                )
              else if (lessons.isEmpty) ...[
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
              if (more != null)
                TextButton.icon(
                  onPressed: more,
                  style: TextButton.styleFrom(foregroundColor: s.action),
                  icon: Icon(
                    error == null
                        ? Icons.expand_more_rounded
                        : Icons.refresh_rounded,
                  ),
                  label: Text(
                    error == null ? 'Show older lessons' : 'Try again',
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
      latest: index == 1,
      firstOlder: index == 2,
      last: index == lessons.length,
      resume: resume == null
          ? null
          : (card) {
              SettingOff.at(card);
              resume!(row);
            },
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) back?.call();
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
              child: NotebookBar(back: back, section: 'History'),
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 850),
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 48),
                    itemCount: lessons.length + 2,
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
  });
  final RecentLesson lesson;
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
                            const SizedBox(width: 8),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: s.lavender,
                            ),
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
                                details,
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
            ],
          ),
        ),
      ],
    );
  }
}
