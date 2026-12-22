import 'package:material_ui/material_ui.dart';

import 'lesson.dart';
import 'question.dart';
import 'study.dart';

class SampleButton extends StatelessWidget {
  const SampleButton({super.key, this.enabled = true});
  final bool enabled;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: enabled
        ? () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const SampleLesson()))
        : null,
    icon: const Icon(Icons.menu_book_rounded),
    label: const Text('Try an offline lesson'),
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
      return (order: order, request: request, reply: text, question: null);
    }
    return (
      order: order,
      request: request,
      reply: text.substring(0, split),
      question: StudyQuestion(
        kind: step == 0 ? 'choice' : 'number',
        prompt: text.substring(split + 2),
        options: step == 0
            ? const ['Half as tall', 'Twice as tall', 'Six times as tall']
            : const [],
        unit: step == 0 ? null : 'm',
      ),
    );
  }

  int step = 0;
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
    payment: 'Offline lesson',
    exchanges: turns,
    phase: LessonPhase.ready,
    draft: draft,
    illustration: (turn) => turn.order == 0 ? const _Shadows() : null,
    send: _answer,
    finished: step == answers.length,
    reconnect: () {},
    leave: () => Navigator.of(context).pop(),
  );
}

class _Shadows extends StatelessWidget {
  const _Shadows();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: AspectRatio(
        aspectRatio: 420 / 166,
        child: CustomPaint(painter: _Sunlight(Study.of(context).dark)),
      ),
    ),
  );
}

/// The rays meet level ground at the same angle. Both triangles use 10 px/m.
class _Sunlight extends CustomPainter {
  const _Sunlight(this.dark);
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 420, size.height / 166);
    final ink = Paint();
    void shape(int color, List<Offset> points) => canvas.drawPath(
      Path()..addPolygon(points, true),
      ink..color = Color(color),
    );
    void rect(int color, double x, double y, double w, double h) =>
        canvas.drawRect(Rect.fromLTWH(x, y, w, h), ink..color = Color(color));
    rect(dark ? 0xff514060 : 0xffffdfbc, 0, 0, 420, 166);
    canvas.drawCircle(
      const Offset(54, 45),
      26,
      ink..color = const Color(0xffffb644),
    );
    canvas.drawCircle(
      const Offset(54, 45),
      19,
      ink..color = const Color(0xffffe796),
    );
    for (final (x, y) in [(88.0, 40.0), (363.0, 57.0), (147.0, 20.0)]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - 28, y, 56, 3),
          const Radius.circular(2),
        ),
        ink..color = const Color(0x99fff7d9),
      );
      canvas.drawOval(Rect.fromLTWH(x - 12, y - 5, 23, 8), ink);
    }
    shape(dark ? 0xff75546d : 0xffffb38a, const [
      Offset(0, 83),
      Offset(78, 115),
      Offset(168, 71),
      Offset(258, 124),
      Offset(374, 76),
      Offset(420, 96),
      Offset(420, 166),
      Offset(0, 166),
    ]);
    shape(dark ? 0xff2c5158 : 0xff69b8a3, const [
      Offset(0, 91),
      Offset(125, 132),
      Offset(238, 107),
      Offset(316, 120),
      Offset(420, 79),
      Offset(420, 166),
      Offset(0, 166),
    ]);
    rect(dark ? 0xff16504f : 0xffbde4ce, 0, 133, 420, 33);
    rect(0xff443247, 114, 115, 3, 20);
    rect(0xff443247, 267, 32, 6, 103);
    for (final (y, w) in [(65.0, 46.0), (40.0, 35.0), (15.0, 24.0)]) {
      shape(0xff10655e, [
        Offset(270, y),
        Offset(270 + w, y + 53),
        Offset(270 - w, y + 53),
      ]);
      shape(0xff278c75, [
        Offset(270, y),
        Offset(270, y + 53),
        Offset(270 - w, y + 53),
      ]);
    }
    for (final (x, h) in [(115.5, 20.0), (270.0, 120.0)]) {
      rect(0xff163d44, x, 133, h / 2, 4);
      final ray = Paint()
        ..color = const Color(0xfffff6c4)
        ..strokeWidth = 1.6;
      for (var i = 0.0; i < h; i += 7) {
        final next = (i + 4).clamp(0, h);
        canvas.drawLine(
          Offset(x + i / 2, 135 - h + i),
          Offset(x + next / 2, 135 - h + next),
          ray,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Sunlight oldDelegate) => oldDelegate.dark != dark;
}
