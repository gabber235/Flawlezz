import 'package:material_ui/material_ui.dart';
import 'package:visual_kit/visual_kit.dart' show StagePalette;

import 'connection.dart';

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
    final p = StagePalette.of(context);
    if (index == 0) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          'Recent lessons',
          style: TextStyle(
            fontFamily: 'packages/visual_kit/Fredoka',
            fontWeight: FontWeight.w600,
            fontSize: 28,
            color: p.ink,
          ),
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
              else if (lessons.isEmpty)
                const Text('Start a lesson from Home to find it here.'),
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
    return InkWell(
      key: ValueKey(lesson.threadId),
      onTap: resume == null ? null : () => resume!(lesson),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title.isEmpty ? 'Untitled lesson' : title,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: p.ink,
              ),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 16,
              children: [
                Text(
                  '${dates.formatShortDate(date)}  ${TimeOfDay.fromDateTime(date).format(context)}',
                  style: TextStyle(color: p.inkSoft),
                ),
                Text(
                  paymentLabel(lesson.provider),
                  style: TextStyle(color: p.mintInk),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = StagePalette.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) back?.call();
      },
      child: Scaffold(
        backgroundColor: p.isNight ? p.skyTop : p.skyBottom,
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
