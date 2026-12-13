// Direction A, "Margin": the lesson reads like a well set page. The tutor
// writes prose in a serif with no bubble; the learner's turns sit to the right
// behind a gold rule, like notes in a margin. The visual is a figure in the
// text column. On a desktop the lesson outline runs down the left.
import 'package:flutter/widgets.dart';
import 'package:visual_kit/visual_kit.dart';

import 'glyphs.dart';
import 'lesson.dart';
import 'shared.dart';

class _Ink {
  const _Ink({
    required this.page,
    required this.rail,
    required this.ink,
    required this.soft,
    required this.faint,
    required this.rule,
    required this.line,
    required this.field,
    required this.onRule,
  });
  final Color page, rail, ink, soft, faint, rule, line, field, onRule;

  static const day = _Ink(
    page: Color(0xFFFAFBFF),
    rail: Color(0xFFF0F2FB),
    ink: Color(0xFF1C1A55),
    soft: Color(0xFF4A4785),
    faint: Color(0xFF7F7CAE),
    rule: Color(0xFFF0A21C),
    line: Color(0xFFE0E2F2),
    field: Color(0xFFFFFFFF),
    onRule: Color(0xFF1C1A55),
  );

  static const night = _Ink(
    page: Color(0xFF17154A),
    rail: Color(0xFF1B1950),
    ink: Color(0xFFEEEDFF),
    soft: Color(0xFFB9B4FF),
    faint: Color(0xFF8E8AD6),
    rule: Color(0xFFFFC53D),
    line: Color(0xFF2B2875),
    field: Color(0xFF201D5C),
    onRule: Color(0xFF211F63),
  );
}

class MarginScreen extends StatelessWidget {
  const MarginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ink = StagePalette.of(context).isNight ? _Ink.night : _Ink.day;
    return ColoredBox(
      color: ink.page,
      child: LayoutBuilder(
        builder: (context, box) {
          final wide = isWide(box);
          return LessonVisual(
            builder: (context, card) => Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (wide) _Outline(ink: ink),
                Expanded(
                  child: Column(
                    children: [
                      if (!wide) _PhoneHeader(ink: ink),
                      Expanded(
                        child: SingleChildScrollView(
                          reverse: true,
                          padding: EdgeInsets.fromLTRB(
                            24,
                            wide ? 48 : 20,
                            24,
                            24,
                          ),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 620),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (final t in turns)
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 22,
                                      ),
                                      child: _turn(t, ink, card),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      _Input(ink: ink),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _turn(Turn t, _Ink ink, Widget Function({double aspect}) card) =>
      switch (t.who) {
        Who.tutor => Text(t.text, style: plexSerif(17, ink.ink)),
        Who.learner => Align(
          alignment: Alignment.centerRight,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Container(
              padding: const EdgeInsets.only(right: 14, top: 2, bottom: 2),
              decoration: BoxDecoration(
                border: Border(right: BorderSide(color: ink.rule, width: 3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    t.text,
                    style: lexend(15.5, ink.soft),
                    textAlign: TextAlign.right,
                  ),
                  if (t.spoken)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Glyph(GlyphKind.mic, color: ink.faint, size: 13),
                          const SizedBox(width: 4),
                          Text('Spoken', style: lexend(12, ink.faint)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        Who.visual => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              card(),
              const SizedBox(height: 10),
              Text(
                t.text,
                style: plexSerif(14.5, ink.soft, italic: true, h: 1.45),
              ),
            ],
          ),
        ),
      };
}

/// A thin track of the lesson's parts: done, now, still to come.
class _Track extends StatelessWidget {
  const _Track({required this.ink});
  final _Ink ink;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 0; i < lessonParts.length; i++) ...[
        if (i > 0) const SizedBox(width: 4),
        Expanded(
          child: Container(
            height: 3,
            decoration: BoxDecoration(
              color: i < currentPart
                  ? ink.soft
                  : i == currentPart
                  ? ink.rule
                  : ink.line,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
      ],
    ],
  );
}

class _PhoneHeader extends StatelessWidget {
  const _PhoneHeader({required this.ink});
  final _Ink ink;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 14, 0, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Glyph(GlyphKind.back, color: ink.ink),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    lessonTitle,
                    style: plexSerif(
                      18,
                      ink.ink,
                      weight: FontWeight.w500,
                      h: 1.2,
                    ),
                  ),
                  Text(
                    lessonParts[currentPart],
                    style: lexend(12.5, ink.faint, h: 1.3),
                  ),
                ],
              ),
            ),
            Glyph(GlyphKind.outline, color: ink.soft),
            const SizedBox(width: 20),
          ],
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.only(left: 32, right: 20),
          child: _Track(ink: ink),
        ),
        const SizedBox(height: 14),
        Container(height: 1, color: ink.line),
      ],
    ),
  );
}

class _Outline extends StatelessWidget {
  const _Outline({required this.ink});
  final _Ink ink;

  @override
  Widget build(BuildContext context) => Container(
    width: 264,
    color: ink.rail,
    padding: const EdgeInsets.fromLTRB(28, 40, 24, 28),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          lessonTitle,
          style: plexSerif(24, ink.ink, weight: FontWeight.w500, h: 1.2),
        ),
        const SizedBox(height: 6),
        Text('Lesson 2 of the mechanics plan', style: lexend(13, ink.faint)),
        const SizedBox(height: 32),
        for (var i = 0; i < lessonParts.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 26,
                  child: Text(
                    '${i + 1}',
                    style: plexSerif(
                      15,
                      i == currentPart ? ink.ink : ink.faint,
                      h: 1.35,
                      weight: i == currentPart ? FontWeight.w500 : null,
                    ),
                  ),
                ),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.only(left: 10),
                    decoration: BoxDecoration(
                      border: Border(
                        left: BorderSide(
                          color: i == currentPart
                              ? ink.rule
                              : const Color(0x00000000),
                          width: 3,
                        ),
                      ),
                    ),
                    child: Text(
                      lessonParts[i],
                      style: lexend(
                        14,
                        i < currentPart
                            ? ink.soft
                            : i == currentPart
                            ? ink.ink
                            : ink.faint,
                        weight: i == currentPart ? FontWeight.w500 : null,
                        h: 1.35,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        const Spacer(),
        Text('About 12 minutes left', style: lexend(13, ink.faint)),
      ],
    ),
  );
}

class _Input extends StatelessWidget {
  const _Input({required this.ink});
  final _Ink ink;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: ink.page,
      border: Border(top: BorderSide(color: ink.line)),
    ),
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: Row(
          children: [
            Expanded(
              child: Container(
                height: 50,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                alignment: Alignment.centerLeft,
                decoration: BoxDecoration(
                  color: ink.field,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: ink.line),
                ),
                child: Text(
                  'Write an answer or a question',
                  style: lexend(15, ink.faint),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Semantics(
              button: true,
              label: 'Speak',
              child: Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: ink.rule,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Glyph(GlyphKind.mic, color: ink.onRule),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
