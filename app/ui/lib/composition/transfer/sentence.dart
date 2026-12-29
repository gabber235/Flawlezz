import 'package:material_ui/material_ui.dart';

import '../../home_palette.dart';
import '../../lesson_key.dart';
import '../../study.dart';
import '../engine.dart';
import 'frame.dart';
import 'sentence_model.dart';

/// Correcting a sentence, then saying it. The learner decides when the attempt
/// is handed over, and the tutor claims no more than its evidence shows.
class SentenceStudy extends StatefulWidget {
  const SentenceStudy({super.key});

  @override
  State<SentenceStudy> createState() => _SentenceStudyState();
}

class _SentenceStudyState extends State<SentenceStudy> {
  final lesson = SentenceLesson();
  final _said = TextEditingController();
  late final _text = _Marked(
    text: lesson.sentence,
    remark: () => lesson.remark,
  );
  var _example = false;
  String? _singular;

  @override
  void initState() {
    super.initState();
    lesson.desk.addListener(_follow);
  }

  /// Undo changes the sentence from outside the field.
  void _follow() {
    if (!lesson.desk.session.dragging && _text.text != lesson.sentence) {
      _text.text = lesson.sentence;
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _said.dispose();
    lesson.desk.dispose();
    super.dispose();
  }

  void _keep() => lesson.keepVersion(_text.text);

  void Function() _after(void Function() ask) => () {
    _keep();
    ask();
  };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: lesson.desk,
    builder: (context, _) {
      final desk = lesson.desk;
      final canStart = !desk.floorHeld && !desk.has('attempt');
      final plural = _singular != null;
      final tryPlural = !plural && lesson.checked && lesson.visitForm == 'fui';
      final solved = plural && lesson.checked && lesson.visitForm == 'fuimos';
      return DeskFrame(
        desk: desk,
        textLayout: true,
        maxWidth: 780,
        topic: 'Talking about yesterday',
        opening: desk.floorHeld
            ? 'Take your time.'
            : plural
            ? 'How would you tell this as “we”?'
            : 'Does the verb fit the story?',
        next: tryPlural
            ? LessonKey(
                label: 'Try the plural',
                icon: Icons.people_outline_rounded,
                onPressed: () {
                  setState(() => _singular = lesson.sentence);
                  desk.returnToWork();
                },
              )
            : plural
            ? LessonKey(
                label: 'End comparison',
                onPressed: () {
                  setState(() => _singular = null);
                  desk.returnToWork();
                },
              )
            : null,
        resolved: solved,
        guidance: Text(
          desk.floorHeld
              ? 'Type what you said and hand it over when you’re ready.'
              : plural
              ? 'Keep the trip in the past. Change the verb so it includes both of you.'
              : 'You went to the market yesterday. Edit the Spanish, then read it aloud.',
        ),
        measures: {
          if (desk.has('attempt')) 'Length': const Ref('attempt', 'length'),
        },
        scene: _paper(context),
        controls: [if (!canStart) _attempt(context)],
        primaryAction: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (lesson.changed &&
                !desk.floorHeld &&
                !desk.busy &&
                !lesson.checked)
              LessonKey(
                tone: KeyTone.accent,
                label: 'Check my version',
                icon: Icons.spellcheck_rounded,
                onPressed: _after(() => lesson.askAboutVersion(plural: plural)),
              ),
            if (canStart)
              LessonKey(
                tone: lesson.changed && !lesson.checked
                    ? KeyTone.quiet
                    : KeyTone.accent,
                icon: Icons.record_voice_over_outlined,
                label: 'Say it aloud',
                onPressed: () {
                  _keep();
                  desk.returnToWork();
                  lesson.startAttempt();
                },
              ),
          ],
        ),
        asks: [
          if (!desk.floorHeld && !lesson.changed)
            (label: 'Give me a hint', onAsk: _after(lesson.askAboutTense)),
          if (lesson.changed && !desk.has('recall'))
            (label: 'Show my first version', onAsk: lesson.recallFirst),
        ],
      );
    },
  );

  Widget _paper(BuildContext context) {
    final study = Study.of(context);
    final desk = lesson.desk;
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 16),
      decoration: BoxDecoration(
        color: study.panel,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: study.rim),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_singular case final original?)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'I went · $original',
                style: TextStyle(
                  fontFamily: Study.hand,
                  fontSize: 18,
                  height: 1.4,
                  color: study.secondary,
                ),
              ),
            ),
          if (desk.has('recall'))
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'First: ${desk.text('recall', 'text')}',
                      style: TextStyle(
                        fontFamily: Study.hand,
                        fontSize: 18,
                        height: 1.4,
                        color: study.secondary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Put the first version away',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => desk.edit({'recall': null}),
                  ),
                ],
              ),
            ),
          Semantics(
            label: 'Your sentence',
            child: TextField(
              key: const Key('sentence'),
              controller: _text,
              maxLines: null,
              onChanged: lesson.type,
              onSubmitted: (_) => _keep(),
              textInputAction: TextInputAction.done,
              style: TextStyle(
                fontFamily: Study.hand,
                fontSize: 29,
                height: 1.55,
                color: study.ink,
              ),
              decoration: const InputDecoration(border: InputBorder.none),
            ),
          ),
          if (desk.session.dragging)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  LessonKey(
                    tone: KeyTone.accent,
                    label: 'Keep',
                    onPressed: _keep,
                  ),
                  LessonKey(
                    icon: Icons.close_rounded,
                    tooltip: 'Discard changes',
                    onPressed: lesson.discardTyping,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _attempt(BuildContext context) {
    final study = Study.of(context);
    final desk = lesson.desk;
    final quiet = TextStyle(fontSize: 15, color: study.secondary);
    if (desk.floorHeld) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_example) ...[
            _Ribbon(said: exampleRecording.said),
            const SizedBox(height: 6),
            Text('Example, not your voice', style: quiet),
          ] else
            TextField(
              key: const Key('attempt'),
              controller: _said,
              autofocus: true,
              maxLines: null,
              style: TextStyle(
                fontFamily: Study.hand,
                fontSize: 21,
                color: study.ink,
              ),
              decoration: InputDecoration(
                hintText: 'No mic here. Write what you said…',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          const SizedBox(height: 12),
          ListenableBuilder(
            listenable: _said,
            builder: (context, _) => Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                Semantics(
                  hint: 'It is your turn until you hand over',
                  child: LessonKey(
                    tone: KeyTone.accent,
                    icon: Icons.front_hand_outlined,
                    label: 'Hand over',
                    onPressed: !_example && _said.text.trim().isEmpty
                        ? null
                        : () {
                            _keep();
                            lesson.handOver(
                              _example ? exampleRecording.said : _said.text,
                              _example ? Evidence.audio : Evidence.transcript,
                            );
                          },
                  ),
                ),
                LessonKey(
                  icon: _example
                      ? Icons.keyboard_outlined
                      : Icons.graphic_eq_rounded,
                  tooltip: _example
                      ? 'Write my own instead'
                      : 'Use an example recording',
                  onPressed: () => setState(() => _example = !_example),
                ),
                LessonKey(
                  icon: Icons.close_rounded,
                  tooltip: 'Leave it for now',
                  onPressed: desk.releaseFloor,
                ),
              ],
            ),
          ),
        ],
      );
    }
    final audio =
        Evidence.named(desk.text('attempt', 'evidence')) == Evidence.audio;
    final older = desk.text('attempt', 'sentence') != lesson.sentence;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Ribbon(said: desk.text('attempt', 'said')),
        const SizedBox(height: 4),
        Wrap(
          spacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              audio ? 'Example, not your voice' : 'Written, not heard',
              semanticsLabel:
                  '${audio ? 'An example recording, not your voice' : 'Written by you. The tutor has not heard your voice'}'
                  '${older ? '. Said before your latest change' : ''}',
              style: quiet,
            ),
            TextButton(
              onPressed: () {
                final said = lesson.takeBack();
                setState(() {
                  _example = audio;
                  if (!audio) _said.text = said;
                });
              },
              child: const Text('Take back'),
            ),
          ],
        ),
      ],
    );
  }
}

/// What was said, false starts and pauses included.
class _Ribbon extends StatelessWidget {
  const _Ribbon({required this.said});
  final String said;

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    return Semantics(
      label: 'What was said: $said',
      excludeSemantics: true,
      child: Wrap(
        spacing: 7,
        runSpacing: 7,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final piece in RegExp(r'…|\.\.\.|[^\s….]+').allMatches(said))
            if (piece[0] == '…' || piece[0] == '...')
              SizedBox(
                width: 46,
                height: 12,
                child: CustomPaint(painter: _Pause(study.lavender)),
              )
            else
              Text(
                piece[0]!,
                style: TextStyle(
                  fontFamily: Study.hand,
                  fontSize: 22,
                  color: study.ink,
                ),
              ),
        ],
      ),
    );
  }
}

class _Pause extends CustomPainter {
  const _Pause(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    for (var x = 5.0; x < size.width; x += 9) {
      canvas.drawCircle(
        Offset(x, size.height / 2),
        2.2,
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_Pause old) => old.color != color;
}

/// Shows the tutor's mark under the words it is about, wherever they now are.
class _Marked extends TextEditingController {
  _Marked({required super.text, required this.remark});
  final ({int start, int end})? Function() remark;

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final mark = remark();
    if (mark == null || mark.end > text.length) {
      return super.buildTextSpan(
        context: context,
        style: style,
        withComposing: withComposing,
      );
    }
    final study = Study.of(context);
    return TextSpan(
      style: style,
      children: [
        TextSpan(text: text.substring(0, mark.start)),
        TextSpan(
          text: text.substring(mark.start, mark.end),
          style: TextStyle(
            backgroundColor: study.gold.withValues(alpha: .28),
            decoration: TextDecoration.underline,
            decorationColor: study.gold,
            decorationThickness: 2,
          ),
        ),
        TextSpan(text: text.substring(mark.end)),
      ],
    );
  }
}
