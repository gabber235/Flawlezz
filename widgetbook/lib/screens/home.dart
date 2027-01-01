import 'package:learner_ui/conversation.dart';
import 'package:learner_ui/home.dart';
import 'package:learner_ui/history.dart';
import 'package:learner_ui/lesson.dart';
import 'package:learner_ui/sign_in.dart';
import 'package:learner_ui/update_note.dart';
import 'package:material_ui/material_ui.dart';
import 'package:visual_kit/visual_kit.dart' show StagePalette;

import 'connection.dart';
import 'library.dart';
import 'memory.dart';

enum HomeFrame {
  greeting,
  plan,
  unavailable,
  update,
  history,
  emptyHistory,
  historyUnavailable,
}

/// Restarting fails here, which shows what the note says then.
class _Update implements Updates {
  @override
  final ValueNotifier<bool> ready = ValueNotifier(true);

  @override
  Future<void> restart() async => throw Exception();

  @override
  void putAway() => ready.value = false;
}

class HomePreview extends StatefulWidget {
  const HomePreview(this.frame, {super.key});
  final HomeFrame frame;

  @override
  State<HomePreview> createState() => _HomePreviewState();
}

class _HomePreviewState extends State<HomePreview> {
  late final updates = widget.frame == HomeFrame.update ? _Update() : null;
  final draft = TextEditingController();
  final lessonDraft = TextEditingController();
  late bool offline = widget.frame == HomeFrame.unavailable;
  bool lesson = false;
  bool short = false;
  bool memory = false, library = false, settings = false;
  late bool history = widget.frame.index >= HomeFrame.history.index;
  late bool failed = widget.frame == HomeFrame.historyUnavailable;
  RecentLesson? selected;
  final recent = <RecentLesson>[
    (
      threadId: 'plots',
      preview: 'Dot plots',
      finished: false,
      provider: 'openai',
      lastActivityAt: DateTime(2026, 3, 10),
    ),
    (
      threadId: 'means',
      preview: 'How do I compare the average heights of two groups of trees?',
      finished: false,
      provider: 'trial',
      lastActivityAt: DateTime(2026, 3, 8),
    ),
    (
      threadId: 'other',
      preview: null,
      finished: false,
      provider: 'trial',
      lastActivityAt: DateTime(2026, 2, 28),
    ),
    for (final (index, name) in [
      'Box plots and quartiles',
      'Why the median ignores one giant tree',
      'Random samples',
    ].indexed)
      (
        threadId: 'older $index',
        preview: name,
        finished: index.isEven,
        provider: 'openai',
        lastActivityAt: DateTime(2026, 2, 20 - 3 * index),
      ),
  ];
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
            ? '# Welcome back.\nWhat would you like to work on today?\n:::aside\nLast time we compared :hand[two samples].\n:::'
            : '# Let’s compare your samples.\n:::more[Why this lesson?]\nYou collected the heights of two groups of trees. We can check how the group sizes affect the average.\n:::',
        activity: null,
        question: null,
        added: const Added(),
        streaming: false,
        order: 0,
        step: 1,
      ),
  ];

  @override
  void dispose() {
    lessonDraft.dispose();
    draft.dispose();
    super.dispose();
  }

  void send(String value) {
    if (value.trim().isEmpty) return;
    setState(() {
      draft.clear();
      final order = turns.length;
      short = value.contains('5 minutes');
      if (!short) topic = value.contains(plots.title) ? plots : averages;
      turns.add((
        speaker: Speaker.learner,
        text: value,
        order: order,
        step: 0,
        activity: null,
        question: null,
        added: const Added(),
        streaming: false,
      ));
      turns.add((
        speaker: Speaker.tutor,
        text: short
            ? 'Let’s use :mint[one pair of trees] and skip the second sample.'
            : 'Let’s use the :sky[heights] of two groups of trees.',
        order: order,
        step: 1,
        activity: null,
        question: null,
        added: const Added(),
        streaming: false,
      ));
    });
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: learnerTheme(StagePalette.of(context)),
    home: library
        ? LibraryPreview(
            LibraryFrame.filled,
            back: () => setState(() => library = false),
          )
        : memory
        ? MemoryPreview(
            MemoryFrame.filled,
            back: () => setState(() => memory = false),
          )
        : settings
        ? connectionFrame(
            context,
            ConnectionFrame.trial,
            choose: (_) => setState(() => settings = false),
          )
        : history
        ? LessonHistory(
            lessons: failed || widget.frame == HomeFrame.emptyHistory
                ? []
                : recent,
            error: failed ? 'Recent lessons are unavailable.' : null,
            more: failed ? () => setState(() => failed = false) : null,
            back: () => setState(() => history = false),
            delete: (_) async => false,
            rename: (_, _) async => false,
            search: (words) async => [
              for (final lesson in recent)
                if (lesson.preview?.toLowerCase().contains(
                      words.toLowerCase(),
                    ) ??
                    false)
                  lesson,
            ],
            resume: (row) => setState(() {
              selected = row;
              history = false;
              lesson = true;
            }),
          )
        : lesson
        ? LessonStage(
            payment: selected?.provider == 'openai' ? 'My OpenAI key' : 'Trial',
            exchanges: offline && selected == null
                ? []
                : [
                    (
                      order: 0,
                      added: const Added(),
                      request: '',
                      question: null,
                      reply:
                          (selected == null
                              ? topic == plots
                              : selected!.threadId == 'plots')
                          ? 'How would you plot three trees of the same height?'
                          : 'Two trees are four and six metres tall. What is their average height?',
                    ),
                  ],
            phase: LessonPhase.ready,
            draft: lessonDraft,
            send: () {},
            reconnect: () {},
            leave: () => setState(() {
              lessonDraft.clear();
              lesson = false;
              selected = null;
            }),
          )
        : UpdateNote(
            updates: updates,
            free: true,
            child: HomeStage(
              payment: 'Trial',
              turns: List.of(turns),
              draft: draft,
              proposal: topic == null
                  ? null
                  : (
                      id: 'fixture',
                      pick: topic!,
                      scope: short ? 'One pair of trees' : 'Two samples',
                      minutes: short ? 5 : 15,
                      alternatives: [
                        if (!short) topic == averages ? plots : averages,
                      ],
                    ),
              send: offline ? null : send,
              start: () => setState(() => lesson = true),
              history: () => setState(() => history = true),
              library: () => setState(() => library = true),
              memory: () => setState(() => memory = true),
              connections: () => setState(() => settings = true),
              notice: offline
                  ? 'Your tutor can’t be reached. Trying again…'
                  : null,
              manual: offline ? () => setState(() => lesson = true) : null,
              retry: offline
                  ? () => setState(() {
                      offline = false;
                      turns.add((
                        speaker: Speaker.tutor,
                        text: 'What are you studying?',
                        activity: null,
                        question: null,
                        added: const Added(),
                        streaming: false,
                        order: 0,
                        step: 1,
                      ));
                    })
                  : null,
            ),
          ),
  );
}
