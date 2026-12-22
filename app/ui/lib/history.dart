import 'package:material_ui/material_ui.dart';

import 'connection.dart';
import 'observatory.dart';
import 'study.dart';

typedef RecentLesson = ({
  String threadId,
  String provider,
  DateTime lastActivityAt,
  String? preview,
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
    final p = Study.of(context);
    if (index == 0) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 22),
        child: Semantics(
          header: true,
          child: Text('Recent lessons', style: p.title(34)),
        ),
      );
    }
    if (index > lessons.length) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            if (loading)
              const LinearProgressIndicator(semanticsLabel: 'Loading lessons')
            else ...[
              if (error != null)
                Semantics(liveRegion: true, child: Text(error!))
              else if (lessons.isEmpty) ...[
                const FoldedBird(size: 72),
                const SizedBox(height: 16),
                Text(
                  'Start a lesson from Home to find it here.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.muted, fontSize: 18),
                ),
              ],
              if (more != null)
                TextButton(
                  onPressed: more,
                  child: Text(
                    error == null ? 'Show older lessons' : 'Try again',
                  ),
                ),
            ],
          ],
        ),
      );
    }
    final dates = MaterialLocalizations.of(context);
    final lesson = lessons[index - 1];
    final title = lesson.preview?.trim() ?? '';
    final date = lesson.lastActivityAt.toLocal();
    return Padding(
      key: ValueKey(lesson.threadId),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Material(
        color: p.sheet,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: p.line),
          borderRadius: BorderRadius.circular(18),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: resume == null ? null : () => resume!(lesson),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 12, 16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title.isEmpty ? 'Untitled lesson' : title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: p.title(21),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 16,
                        runSpacing: 4,
                        children: [
                          Text(
                            '${dates.formatShortDate(date)}  ${TimeOfDay.fromDateTime(date).format(context)}',
                            style: TextStyle(color: p.muted, fontSize: 15),
                          ),
                          Text(
                            paymentLabel(lesson.provider),
                            style: TextStyle(color: p.accent, fontSize: 15),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Icons.chevron_right_rounded, color: p.accent),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Study.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) back?.call();
      },
      child: Scaffold(
        backgroundColor: p.paper,
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextButton.icon(
                    onPressed: back,
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('Home'),
                  ),
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.only(bottom: 24),
                      itemCount: lessons.length + 2,
                      itemBuilder: _item,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
