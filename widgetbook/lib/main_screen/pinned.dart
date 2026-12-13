// Direction B, "Pinned stage": the visual is lifted out of the stream and
// pinned where it stays in view while the conversation scrolls: across the
// top on a phone, as a whole pane on a desktop. The chat around it is quiet,
// compact message bubbles on neutral chrome, so the stage is the only colour.
import 'package:flutter/widgets.dart';
import 'package:visual_kit/visual_kit.dart';

import 'glyphs.dart';
import 'lesson.dart';
import 'shared.dart';

class _Chrome {
  const _Chrome({
    required this.back,
    required this.pane,
    required this.ink,
    required this.soft,
    required this.faint,
    required this.tutorBubble,
    required this.learnerBubble,
    required this.onLearner,
    required this.line,
    required this.accent,
    required this.onAccent,
  });
  final Color back, pane, ink, soft, faint, tutorBubble, learnerBubble;
  final Color onLearner, line, accent, onAccent;

  static const day = _Chrome(
    back: Color(0xFFEDEFF5),
    pane: Color(0xFFF7F8FB),
    ink: Color(0xFF181A33),
    soft: Color(0xFF50546F),
    faint: Color(0xFF7D8099),
    tutorBubble: Color(0xFFFFFFFF),
    learnerBubble: Color(0xFF3B37C4),
    onLearner: Color(0xFFFFFFFF),
    line: Color(0xFFDDE0EA),
    accent: Color(0xFF3B37C4),
    onAccent: Color(0xFFFFFFFF),
  );

  static const night = _Chrome(
    back: Color(0xFF1A1B36),
    pane: Color(0xFF20223F),
    ink: Color(0xFFF0F1FA),
    soft: Color(0xFFB5B8D3),
    faint: Color(0xFF8D90B0),
    tutorBubble: Color(0xFF2A2D4F),
    learnerBubble: Color(0xFF4B47D6),
    onLearner: Color(0xFFFFFFFF),
    line: Color(0xFF33365A),
    accent: Color(0xFFFFC53D),
    onAccent: Color(0xFF211F63),
  );
}

class PinnedScreen extends StatelessWidget {
  const PinnedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ch = StagePalette.of(context).isNight ? _Chrome.night : _Chrome.day;
    return ColoredBox(
      color: ch.back,
      child: LayoutBuilder(
        builder: (context, box) => LessonVisual(
          builder: (context, card) =>
              isWide(box) ? _wide(ch, card, box) : _phone(ch, card),
        ),
      ),
    );
  }

  Widget _phone(_Chrome ch, Widget Function({double aspect}) card) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _TopBar(ch: ch),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
        child: card(aspect: 16 / 9),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
        child: _Parts(ch: ch, compact: true),
      ),
      Container(height: 1, color: ch.line),
      Expanded(child: _Thread(ch: ch)),
      _Composer(ch: ch),
    ],
  );

  Widget _wide(
    _Chrome ch,
    Widget Function({double aspect}) card,
    BoxConstraints box,
  ) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Container(
        width: box.maxWidth < 1000 ? 360 : 420,
        decoration: BoxDecoration(
          color: ch.pane,
          border: Border(right: BorderSide(color: ch.line)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _TopBar(ch: ch),
            Expanded(child: _Thread(ch: ch)),
            _Composer(ch: ch),
          ],
        ),
      ),
      Expanded(
        child: LayoutBuilder(
          builder: (context, stage) {
            final aspect = stage.maxWidth / stage.maxHeight > 1.5
                ? 16 / 9
                : 16 / 10;
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(40, 36, 40, 32),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 820),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        lessonTitle,
                        style: fredoka(30, ch.ink, weight: FontWeight.w600),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        turns.firstWhere((t) => t.who == Who.visual).text,
                        style: lexend(15, ch.soft),
                      ),
                      const SizedBox(height: 20),
                      card(aspect: aspect),
                      const SizedBox(height: 22),
                      _Parts(ch: ch, compact: false),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ],
  );
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.ch});
  final _Chrome ch;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 56,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          Glyph(GlyphKind.back, color: ch.ink),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              lessonTitle,
              style: fredoka(19, ch.ink, weight: FontWeight.w600),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(
            '${currentPart + 1} of ${lessonParts.length}',
            style: lexend(13, ch.faint),
          ),
        ],
      ),
    ),
  );
}

/// The lesson's parts as a segmented track; the wide form names each part.
class _Parts extends StatelessWidget {
  const _Parts({required this.ch, required this.compact});
  final _Chrome ch;
  final bool compact;

  Color _color(int i) => i < currentPart
      ? ch.soft
      : i == currentPart
      ? ch.accent
      : ch.line;

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return Row(
        children: [
          Expanded(
            child: Text(
              lessonParts[currentPart],
              style: lexend(13.5, ch.ink, weight: FontWeight.w500),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          for (var i = 0; i < lessonParts.length; i++)
            Container(
              margin: const EdgeInsets.only(left: 4),
              width: i == currentPart ? 18 : 6,
              height: 6,
              decoration: BoxDecoration(
                color: _color(i),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < lessonParts.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: _color(i),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  lessonParts[i],
                  style: lexend(
                    13,
                    i == currentPart ? ch.ink : ch.faint,
                    weight: i == currentPart ? FontWeight.w500 : null,
                    h: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Thread extends StatelessWidget {
  const _Thread({required this.ch});
  final _Chrome ch;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    reverse: true,
    padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, t) in turns.indexed)
          Padding(
            padding: EdgeInsets.only(
              top: i > 0 && turns[i - 1].who == t.who ? 4 : 12,
            ),
            child: switch (t.who) {
              Who.tutor => _Bubble(ch: ch, text: t.text, mine: false),
              Who.learner => _Bubble(ch: ch, text: t.text, mine: true),
              Who.visual => _PinnedMarker(ch: ch),
            },
          ),
      ],
    ),
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.ch, required this.text, required this.mine});
  final _Chrome ch;
  final String text;
  final bool mine;

  @override
  Widget build(BuildContext context) => Align(
    alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 330),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: mine ? ch.learnerBubble : ch.tutorBubble,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(mine ? 18 : 6),
            bottomRight: Radius.circular(mine ? 6 : 18),
          ),
        ),
        child: Text(
          text,
          style: lexend(14.5, mine ? ch.onLearner : ch.ink, h: 1.42),
        ),
      ),
    ),
  );
}

/// Where the visual appeared in the conversation; the visual itself is pinned.
class _PinnedMarker extends StatelessWidget {
  const _PinnedMarker({required this.ch});
  final _Chrome ch;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Expanded(child: Container(height: 1, color: ch.line)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              Glyph(GlyphKind.expand, color: ch.faint, size: 14),
              const SizedBox(width: 6),
              Text('Visual pinned: the launch', style: lexend(12.5, ch.faint)),
            ],
          ),
        ),
        Expanded(child: Container(height: 1, color: ch.line)),
      ],
    ),
  );
}

class _Composer extends StatelessWidget {
  const _Composer({required this.ch});
  final _Chrome ch;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 6, 12, 14),
    child: Container(
      height: 52,
      padding: const EdgeInsets.only(left: 6, right: 6),
      decoration: BoxDecoration(
        color: ch.tutorBubble,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: ch.line),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            height: 40,
            child: Center(child: Glyph(GlyphKind.mic, color: ch.soft)),
          ),
          const SizedBox(width: 2),
          Expanded(
            child: Text('Reply', style: lexend(14.5, ch.faint), maxLines: 1),
          ),
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: ch.accent.withValues(alpha: .18),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Glyph(GlyphKind.send, color: ch.accent, size: 20),
          ),
        ],
      ),
    ),
  );
}
