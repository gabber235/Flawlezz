import 'package:learner_ui/conversation.dart';
import 'package:learner_ui/picture.dart';
import 'package:learner_ui/source.dart';
import 'package:learner_ui/composition/network/book.dart';
import 'package:learner_ui/composition/network/desk.dart';
import 'package:learner_ui/lesson.dart';
import 'package:learner_ui/question.dart';
import 'package:learner_ui/sample.dart';
import 'package:learner_ui/sign_in.dart';
import 'package:material_ui/material_ui.dart';
import 'package:visual_kit/visual_kit.dart' show StagePalette;

enum LessonFrame {
  request,
  sample,
  writing,
  interrupted,
  ready,
  equation,
  number,
  material,
  recovered,
  exhausted,
}

class LessonPreview extends StatefulWidget {
  const LessonPreview(this.frame, {super.key});
  final LessonFrame frame;

  @override
  State<LessonPreview> createState() => _LessonPreviewState();
}

class _LessonPreviewState extends State<LessonPreview> {
  final drawing = NetworkBook.sketch();
  late final draft = TextEditingController(
    text:
        widget.frame == LessonFrame.recovered ||
            widget.frame == LessonFrame.exhausted
        ? 'The shadow would be shorter.'
        : widget.frame == LessonFrame.material
        ? 'Is this the same idea?'
        : '',
  );

  late final attached = Attachments(
    sources: const [],
    held: [
      if (widget.frame == LessonFrame.material)
        AttachedText(const SourceFile(name: 'My notes on scale.md', pages: [])),
    ],
  );

  @override
  void dispose() {
    attached.dispose();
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
      home: widget.frame == LessonFrame.sample
          ? const SampleLesson()
          : LessonStage(
              payment: 'Trial',
              canvas: (_) =>
                  NetworkDesk(book: drawing, inLesson: true, leave: () {}),
              phase: phase,
              draft: draft,
              attached: attached,
              exchanges: [
                if (widget.frame != LessonFrame.request) ...[
                  (
                    order: 0,
                    question: null,
                    added: const Added(),
                    request: 'How can I measure a tree without climbing it?',
                    reply:
                        'You have a metre stick and a sunny afternoon. What could you compare?',
                  ),
                  (
                    order: 1,
                    added: Added(
                      texts: [
                        if (widget.frame == LessonFrame.material)
                          'Similar triangles, chapter 4',
                      ],
                    ),
                    request: 'The lengths of their shadows.',
                    question: switch (widget.frame) {
                      LessonFrame.number => const StudyQuestion(
                        kind: 'number',
                        prompt: 'How tall is the tree?',
                        unit: 'm',
                      ),
                      _ => null,
                    },
                    reply: switch (widget.frame) {
                      LessonFrame.number =>
                        'A metre stick casts a half-metre shadow. The tree’s shadow is six metres long.',
                      _ =>
                        widget.frame == LessonFrame.equation
                            ? 'The stick is 1 metre tall and casts a half-metre shadow. The tree’s shadow is 6 metres long. The ratios match.\n\n'
                                  r'$$\frac{1}{0.5} = \frac{h}{6}$$'
                                  '\n\nHow tall is the tree?'
                            : _shadow(phase),
                    },
                  ),
                ],
              ],
              notice: switch (widget.frame) {
                LessonFrame.interrupted =>
                  'Reconnecting… You can keep writing.',
                LessonFrame.exhausted => 'You’ve used all your trial credit.',
                LessonFrame.recovered =>
                  'Your message may still arrive. Check for it before sending again.',
                _ => null,
              },
              send: () {},
              reconnect: () {},
              leave: () {},
            ),
    );
  }

  String _shadow(LessonPhase phase) =>
      phase == LessonPhase.ready || phase == LessonPhase.blocked
      ? 'The stick casts a shadow half a metre long. The tree’s shadow reaches six metres.\n\nHow tall is the tree?'
      : 'The stick casts a shadow half a metre long. The tree’s shadow';
}
