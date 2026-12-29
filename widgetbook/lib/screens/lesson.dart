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
  choice,
  order,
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
      home: widget.frame == LessonFrame.sample
          ? const SampleLesson()
          : LessonStage(
              payment: 'Hosted trial',
              canvas: (_) =>
                  NetworkDesk(book: drawing, inLesson: true, leave: () {}),
              phase: phase,
              draft: draft,
              material: widget.frame == LessonFrame.material
                  ? 'My notes on scale'
                  : null,
              dropMaterial: () {},
              exchanges: [
                if (widget.frame != LessonFrame.request) ...[
                  (
                    order: 0,
                    question: null,
                    picture: null,
                    material: null,
                    request: 'How can I measure a tree without climbing it?',
                    reply:
                        'You have a metre stick and a sunny afternoon. What could you compare?',
                  ),
                  (
                    order: 1,
                    picture: null,
                    material: widget.frame == LessonFrame.material
                        ? 'Similar triangles, chapter 4'
                        : null,
                    request: 'The lengths of their shadows.',
                    question: switch (widget.frame) {
                      LessonFrame.choice => const StudyQuestion(
                        kind: 'choice',
                        prompt:
                            'What stays the same for the tree and the stick?',
                        options: [
                          'The length of the shadow',
                          'The ratio of height to shadow',
                          'The height above the ground',
                        ],
                      ),
                      LessonFrame.number => const StudyQuestion(
                        kind: 'number',
                        prompt: 'How tall is the tree?',
                        unit: 'm',
                      ),
                      LessonFrame.order => const StudyQuestion(
                        kind: 'order',
                        prompt: 'How would you measure the tree?',
                        options: [
                          'Scale up to the tree',
                          'Measure both shadows',
                          'Find the stick’s height-to-shadow ratio',
                        ],
                      ),
                      _ => null,
                    },
                    reply: switch (widget.frame) {
                      LessonFrame.choice =>
                        'The sun hits both objects at the same angle.',
                      LessonFrame.number =>
                        'A metre stick casts a half-metre shadow. The tree’s shadow is six metres long.',
                      LessonFrame.order =>
                        'You have a metre stick and a tape measure.',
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

  String _shadow(LessonPhase phase) =>
      phase == LessonPhase.ready || phase == LessonPhase.blocked
      ? 'The stick casts a shadow half a metre long. The tree’s shadow reaches six metres.\n\nHow tall is the tree?'
      : 'The stick casts a shadow half a metre long. The tree’s shadow';
}
