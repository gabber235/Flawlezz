import 'package:learner_ui/lesson.dart';
import 'package:learner_ui/sign_in.dart';
import 'package:material_ui/material_ui.dart';
import 'package:visual_kit/visual_kit.dart' show StagePalette;

enum LessonFrame { request, writing, interrupted, ready, recovered, exhausted }

class LessonPreview extends StatefulWidget {
  const LessonPreview(this.frame, {super.key});
  final LessonFrame frame;

  @override
  State<LessonPreview> createState() => _LessonPreviewState();
}

class _LessonPreviewState extends State<LessonPreview> {
  late final draft = TextEditingController(
    text:
        widget.frame == LessonFrame.recovered ||
            widget.frame == LessonFrame.exhausted
        ? 'The shadow would be shorter.'
        : '',
  );

  @override
  void dispose() {
    draft.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final phase = switch (widget.frame) {
      LessonFrame.exhausted => LessonPhase.blocked,
      LessonFrame.writing => LessonPhase.writing,
      LessonFrame.interrupted => LessonPhase.interrupted,
      _ => LessonPhase.ready,
    };
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: learnerTheme(StagePalette.of(context)),
      home: LessonStage(
        payment: 'Hosted trial',
        phase: phase,
        draft: draft,
        exchanges: [
          if (widget.frame != LessonFrame.request) ...[
            (
              order: 0,
              request: 'How can I measure a tree without climbing it?',
              reply:
                  'You have a metre stick and a sunny afternoon. What could you compare?',
            ),
            (
              order: 1,
              request: 'The lengths of their shadows.',
              reply: phase == LessonPhase.ready || phase == LessonPhase.blocked
                  ? 'The stick casts a shadow half a metre long. The tree’s shadow reaches six metres.\n\nHow tall is the tree?'
                  : 'The stick casts a shadow half a metre long. The tree’s shadow',
            ),
          ],
        ],
        notice: switch (widget.frame) {
          LessonFrame.interrupted =>
            'Updates stopped. Reconnect to check the reply without sending again.',
          LessonFrame.exhausted => 'Your trial budget is used up.',
          LessonFrame.recovered =>
            'Your message hasn’t appeared. Check the lesson before sending again.',
          _ => null,
        },
        send: () {},
        reconnect: () {},
        leave: () {},
      ),
    );
  }
}
