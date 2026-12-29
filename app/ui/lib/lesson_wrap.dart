import 'package:material_ui/material_ui.dart';

import 'equations.dart';
import 'home_palette.dart';
import 'lesson.dart' show Answered, Exchange;
import 'lesson_ink.dart';
import 'lesson_key.dart';
import 'lesson_notebook.dart';
import 'added_text.dart';
import 'picture.dart';
import 'study.dart';

/// How far finishing the lesson is.
enum Finishing { idle, saving, failed }

/// The end of a lesson: what the learner said and made, with nothing left to
/// do. It names no gaps and gives no score.
class LessonWrap extends StatelessWidget {
  const LessonWrap({
    super.key,
    required this.exchanges,
    required this.finishing,
    required this.finish,
    required this.keepGoing,
  });
  final List<Exchange> exchanges;
  final Finishing finishing;
  final VoidCallback finish, keepGoing;

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    final answered = [
      for (final (i, turn) in exchanges.indexed)
        if (exchanges.elementAtOrNull(i + 1) case final answer?
            when answer.answered)
          (question: askedIn(turn), answer: answer),
    ];
    final saving = finishing == Finishing.saving;
    final work = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final one in answered)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (one.question.isNotEmpty)
                  Text.rich(
                    tutorSpan(
                      one.question,
                      TextStyle(
                        fontSize: 15.5,
                        height: 1.35,
                        color: study.secondary,
                      ),
                      compact: true,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                const SizedBox(height: 2),
                if (one.answer.picture case final shown?)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, bottom: 4),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: LearnerPicture(shown, width: 112, height: 84),
                    ),
                  ),
                if (one.answer.material case final title?)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: AddedText(title),
                  ),
                if (one.answer.request.isNotEmpty)
                  Text(
                    one.answer.request,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: Study.hand,
                      fontSize: 19,
                      height: 1.35,
                      color: study.lavender,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
    final actions = [
      if (finishing == Finishing.failed)
        Semantics(
          liveRegion: true,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              'Couldn’t finish the lesson. Try again.',
              style: TextStyle(color: study.ink, fontSize: 16),
            ),
          ),
        ),
      const SizedBox(height: 4),
      if (saving)
        SizedBox(
          height: 48,
          child: Row(
            children: [
              const WritingPencil(width: 56),
              const SizedBox(width: 10),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    'Finishing your lesson…',
                    style: TextStyle(color: study.secondary, fontSize: 16),
                  ),
                ),
              ),
            ],
          ),
        )
      else
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            LessonKey(
              onPressed: finish,
              icon: Icons.check_rounded,
              label: finishing == Finishing.failed
                  ? 'Try again'
                  : 'Finish lesson',
              tone: KeyTone.accent,
            ),
            LessonKey(onPressed: keepGoing, label: 'Keep going'),
          ],
        ),
    ];
    final heading = Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text('Your work', style: study.title(24)),
          ),
          const SizedBox(height: 4),
          Text(
            'Leave to continue later. Finish to start fresh on Home.',
            style: TextStyle(
              color: study.secondary,
              fontSize: 16,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, box) {
        // The way out stays in reach however much there is to look back on.
        final roomy =
            box.maxHeight >= 260 * MediaQuery.textScalerOf(context).scale(1);
        final column = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            heading,
            if (roomy)
              Flexible(child: SingleChildScrollView(child: work))
            else
              work,
            ...actions,
          ],
        );
        return roomy ? column : SingleChildScrollView(child: column);
      },
    );
  }
}
