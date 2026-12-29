import 'package:material_ui/material_ui.dart';

import 'composition/network/book.dart';
import 'composition/network/desk.dart';
import 'lesson.dart';
import 'question.dart';
import 'sign_in_reveal.dart';

class SampleButton extends StatelessWidget {
  const SampleButton({super.key, this.enabled = true});
  final bool enabled;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: enabled
        ? () => Navigator.of(context).push(
            PageRouteBuilder<void>(
              transitionDuration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : EntryDestination.lesson.duration,
              reverseTransitionDuration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 550),
              pageBuilder: (_, _, _) => const SampleLesson(),
              transitionsBuilder: (_, progress, _, child) => Arrival(
                destination: EntryDestination.lesson,
                progress: progress,
                child: child,
              ),
            ),
          )
        : null,
    icon: const Icon(Icons.menu_book_rounded),
    label: const Text('Try a sample lesson'),
  );
}

/// A short, self-contained introduction. Closing the route drops every answer.
class SampleLesson extends StatefulWidget {
  const SampleLesson({super.key});

  @override
  State<SampleLesson> createState() => _SampleLessonState();
}

class _SampleLessonState extends State<SampleLesson> {
  static const questions = [
    'A 2-metre pole casts a 1-metre shadow. The tree beside it casts a 6-metre shadow.\n\nHow many times as tall as its shadow is the pole?',
    'The sunlight hits both at the same angle.\n\nIf the tree’s shadow is 6 metres long, how tall is the tree in metres?',
    'The heights and shadows form similar triangles.\n\n'
        r'$$\frac{2}{1} = \frac{12}{6}$$'
        '\n\nAt that same moment, how long is a 3-metre signpost’s shadow in metres?',
    'To measure a tree yourself, compare its shadow with one from an object of known height. Measure both at the same time on level ground.',
  ];
  static const feedback = [
    'Exactly. The pole is twice as tall as its shadow.',
    'Yes, 12 metres.',
    'Exactly, 1.5 metres. You used the same ratio in reverse.',
  ];
  static const solutions = [
    'Two 1-metre lengths fit along the pole. That gives 2 ÷ 1 = 2, so the pole is twice as tall as its shadow.',
    'Double the shadow length to get the height. The tree is 6 × 2 = 12 metres tall.',
    'To go from height to shadow, divide by two. The signpost casts a shadow of 3 ÷ 2 = 1.5 metres.',
  ];
  static const hints = [
    'Divide the pole’s height by its shadow length.\n\nWhat is 2 divided by 1?',
    'Each metre of shadow stands for two metres of height.\n\nWhat is 6 times 2?',
    'This time you know the height. The shadow is half as long.\n\nWhat is half of 3?',
  ];
  static const answers = [2, 12, 1.5];
  final draft = TextEditingController();
  final turns = <Exchange>[_turn(0, '', questions.first, 0)];

  static Exchange _turn(int order, String request, String text, int step) {
    final split = text.lastIndexOf('\n\n');
    if (step == answers.length || split < 0) {
      return (
        order: order,
        picture: null,
        material: null,
        request: request,
        reply: text,
        question: null,
      );
    }
    return (
      order: order,
      picture: null,
      material: null,
      request: request,
      reply: text.substring(0, split),
      question: StudyQuestion(
        kind: 'number',
        prompt: text.substring(split + 2),
        unit: step == 0 ? null : 'm',
      ),
    );
  }

  int step = 0;
  late final book = _shadowDrawing();

  NetworkBook _shadowDrawing() {
    final drawings = NetworkBook.sketch();
    drawings.labels[0] = 'Pole & shadow';
    // Both shadows use the same scale of 50 drawing units per metre.
    const top = Offset(-160, -24), base = Offset(-160, 76);
    const tip = Offset(-110, 76);
    drawings.current.illustrate(
      strokes: [
        [top, base],
        [base, tip],
        for (var i = 0; i < 10; i++)
          [
            Offset.lerp(top, tip, i / 10)!,
            Offset.lerp(top, tip, (i + .56) / 10)!,
          ],
        const [Offset(-160, 60), Offset(-144, 60)],
        const [Offset(-144, 60), Offset(-144, 76)],
        const [Offset(0, 76), Offset(300, 76)],
        const [Offset(0, 69), Offset(0, 83)],
        const [Offset(300, 69), Offset(300, 83)],
      ],
      notes: {
        const Offset(-236, 24): 'Pole\n2 m',
        const Offset(-135, 126): 'Shadow\n1 m',
        const Offset(150, 132): 'Tree shadow\n6 m',
      },
    );
    return drawings;
  }

  bool hinted = false;

  @override
  void dispose() {
    draft.dispose();
    super.dispose();
  }

  void _answer() {
    final text = draft.text.trim();
    if (text.isEmpty || step == answers.length) return;
    final value = text
        .toLowerCase()
        .replaceAll(',', '.')
        .replaceFirst(RegExp(r'\s*(?:m|metres?|meters?|times|x|×)?[.!]?$'), '');
    final number = switch (value) {
      'twice' || 'two' || 'twice as tall' => 2,
      'half as tall' => 0.5,
      'six times as tall' => 6,
      'twelve' => 12,
      '1½' || '1 1/2' || '3/2' => 1.5,
      _ => num.tryParse(value),
    };
    setState(() {
      final String reply;
      if (number == null || !number.isFinite) {
        reply = 'Try a number, like 4 or 0.5.\n\n${hints[step]}';
      } else if (number != answers[step] && !hinted) {
        hinted = true;
        reply = hints[step];
      } else {
        final explanation = number == answers[step]
            ? feedback[step]
            : solutions[step];
        hinted = false;
        step++;
        reply = '$explanation\n\n${questions[step]}';
      }
      turns.add(_turn(turns.length, text, reply, step));
      draft.clear();
    });
  }

  @override
  Widget build(BuildContext context) => LessonStage(
    title: 'Offline lesson',
    payment: 'Offline lesson',
    canvas: (_) => NetworkDesk(
      book: book,
      inLesson: true,
      leave: () => Navigator.of(context).pop(),
    ),
    exchanges: turns,
    phase: LessonPhase.ready,
    draft: draft,
    send: _answer,
    finished: step == answers.length,
    reconnect: () {},
    leave: () => Navigator.of(context).pop(),
  );
}
