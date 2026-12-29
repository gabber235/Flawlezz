import 'package:material_ui/material_ui.dart';

import '../observatory.dart' show TutorBird;
import '../study.dart';

/// The speaker stays in place. Only the new thought takes the floor.
/// Short-lived outgoing words never receive input or reach a screen reader.
class LessonTurn extends StatelessWidget {
  const LessonTurn({
    super.key,
    required this.title,
    required this.detail,
    required this.roomy,
    this.next,
    this.resolved = false,
    this.topic,
  });

  final String title;
  final Widget detail;
  final bool roomy, resolved;
  final Widget? next;
  final String? topic;

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    final still = MediaQuery.disableAnimationsOf(context);
    const duration = Duration(milliseconds: 320);
    final bird = ExcludeSemantics(child: TutorBird(size: roomy ? 76 : 40));
    final content = Column(
      key: ValueKey(title),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: study.title(roomy ? 31 : 22).copyWith(height: 1.18)),
        const SizedBox(height: 6),
        DefaultTextStyle.merge(
          style: TextStyle(
            fontFamily: Study.reading,
            fontSize: roomy ? 18 : 16,
            height: 1.35,
            color: study.muted,
          ),
          child: detail,
        ),
      ],
    );
    final words = Semantics(
      container: true,
      header: true,
      liveRegion: true,
      label: topic,
      child: still
          ? content
          : AnimatedSwitcher(
              duration: duration,
              reverseDuration: const Duration(milliseconds: 100),
              switchInCurve: Curves.easeOutCubic,
              layoutBuilder: (current, old) => Stack(
                alignment: Alignment.topLeft,
                children: [
                  for (final previous in old)
                    Positioned.fill(
                      child: ExcludeSemantics(
                        child: IgnorePointer(
                          child: OverflowBox(
                            alignment: Alignment.topLeft,
                            maxHeight: double.infinity,
                            child: previous,
                          ),
                        ),
                      ),
                    ),
                  ?current,
                ],
              ),
              child: content,
            ),
    );
    final action = still || next == null
        ? next
        : TweenAnimationBuilder<double>(
            key: ValueKey(title),
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 400),
            curve: Curves.easeOutCubic,
            child: next,
            builder: (_, t, child) => Opacity(
              opacity: t,
              child: Transform.translate(
                offset: Offset(0, 5 * (1 - t)),
                child: child,
              ),
            ),
          );
    return LayoutBuilder(
      builder: (context, box) {
        final inline =
            box.maxWidth >= MediaQuery.textScalerOf(context).scale(780);
        final row = Row(
          children: [
            TweenAnimationBuilder<double>(
              key: ValueKey(resolved),
              duration: still
                  ? Duration.zero
                  : const Duration(milliseconds: 760),
              tween: Tween(begin: 0, end: 1),
              child: bird,
              builder: (_, t, child) {
                final lift = resolved && !still ? 4 * t * (1 - t) : 0.0;
                return Transform.translate(
                  offset: Offset(4 * lift, -10 * lift),
                  child: Transform.rotate(angle: -.14 * lift, child: child),
                );
              },
            ),
            SizedBox(width: roomy ? 20 : 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  words,
                  if (!inline && action != null) ...[
                    const SizedBox(height: 8),
                    action,
                  ],
                ],
              ),
            ),
            if (inline && action != null) ...[
              const SizedBox(width: 20),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: box.maxWidth * .28),
                child: action,
              ),
            ],
          ],
        );
        return still
            ? row
            : AnimatedSize(
                duration: duration,
                alignment: Alignment.topLeft,
                clipBehavior: Clip.none,
                curve: Curves.easeOutCubic,
                child: row,
              );
      },
    );
  }
}
