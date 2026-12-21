import 'package:learner_ui/conversation.dart';
import 'package:learner_ui/home.dart';
import 'package:learner_ui/lesson.dart';
import 'package:learner_ui/sign_in.dart';
import 'package:material_ui/material_ui.dart';
import 'package:visual_kit/visual_kit.dart' show StagePalette;

enum HomeFrame { greeting, plan, unavailable }

class HomePreview extends StatefulWidget {
  const HomePreview(this.frame, {super.key});
  final HomeFrame frame;

  @override
  State<HomePreview> createState() => _HomePreviewState();
}

class _HomePreviewState extends State<HomePreview> {
  final draft = TextEditingController();
  late bool offline = widget.frame == HomeFrame.unavailable;
  bool lesson = false;
  static const averages = (
    title: 'Sample averages',
    why: 'Compare two groups before combining them.',
  );
  static const plots = (
    title: 'Dot plots',
    why: 'See how the same average can hide a different spread.',
  );
  late Option? topic = widget.frame == HomeFrame.plan ? averages : null;
  late final turns = <Turn>[
    if (!offline)
      (
        speaker: Speaker.tutor,
        text: topic == null
            ? 'What are you studying?'
            : 'Shall we compare the two samples you collected?',
        streaming: false,
        order: 0,
        step: 1,
      ),
  ];

  @override
  void dispose() {
    draft.dispose();
    super.dispose();
  }

  void send(String value) {
    if (value.trim().isEmpty) return;
    setState(() {
      draft.clear();
      final order = turns.length;
      topic = value.contains(plots.title) ? plots : averages;
      turns.add((
        speaker: Speaker.learner,
        text: value,
        order: order,
        step: 0,
        streaming: false,
      ));
      turns.add((
        speaker: Speaker.tutor,
        text: 'Let’s use the heights of two groups of trees.',
        order: order,
        step: 1,
        streaming: false,
      ));
    });
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: learnerTheme(StagePalette.of(context)),
    home: lesson
        ? LessonEntrance(
            child: LessonStage(
              payment: 'Hosted trial',
              exchanges: offline
                  ? []
                  : [
                      (
                        order: 0,
                        request: '',
                        reply: topic == plots
                            ? 'How would you plot three trees of the same height?'
                            : 'Two trees are four and six metres tall. What is their average height?',
                      ),
                    ],
              phase: LessonPhase.ready,
              draft: draft,
              send: () {},
              reconnect: () {},
              leave: () => setState(() => lesson = false),
            ),
          )
        : HomeStage(
            payment: 'Hosted trial',
            turns: List.of(turns),
            draft: draft,
            proposal: topic == null
                ? null
                : (
                    id: 'fixture',
                    pick: topic!,
                    scope: 'Two samples',
                    minutes: 15,
                    alternatives: [topic == averages ? plots : averages],
                  ),
            send: offline ? null : send,
            start: () => setState(() => lesson = true),
            connections: null,
            notice: offline
                ? 'Home is unavailable. Reconnect or enter a lesson directly.'
                : null,
            manual: offline ? () => setState(() => lesson = true) : null,
            retry: offline
                ? () => setState(() {
                    offline = false;
                    turns.add((
                      speaker: Speaker.tutor,
                      text: 'What are you studying?',
                      streaming: false,
                      order: 0,
                      step: 1,
                    ));
                  })
                : null,
          ),
  );
}
