import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'equations.dart';
import 'lesson.dart' show Answered, Exchange;
import 'lesson_ink.dart';
import 'lesson_key.dart';
import 'observatory.dart';
import 'added_text.dart';
import 'picture.dart';
import 'home_palette.dart';
import 'study.dart';
import 'sources.dart';

/// Pages this wide have room for a margin beside the text.
bool isRoomy(double width) => width >= 720;

/// The blank edge left and right of everything on a page.
double pageEdge(double width, {required bool compact}) => compact
    ? 16
    : isRoomy(width)
    ? 48
    : 22;

/// One turn to read: the learner's words beside or above the tutor's.
class LessonPage extends StatefulWidget {
  const LessonPage({
    super.key,
    required this.turn,
    required this.complete,
    required this.writing,
    required this.compact,
    required this.answering,
    this.illustration,
    this.question,
    this.readAloud,
  });
  final Exchange turn;

  /// Whether the reply has all its text.
  final bool complete;

  /// Whether the tutor is at work on this turn right now.
  final bool writing;
  final bool compact;

  /// Has focus while the learner writes an answer.
  final FocusNode answering;
  final Widget? illustration, question, readAloud;

  @override
  State<LessonPage> createState() => _LessonPageState();
}

class _LessonPageState extends State<LessonPage> {
  final scroll = ScrollController();

  // A new reply starts at its first line and stays there, because text comes
  // in faster than anyone reads. It follows once the learner goes to the end.
  bool following = false;
  bool more = false;
  double? height;

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  bool _measured(ScrollMetrics metrics) {
    if (metrics.axis != Axis.vertical) return false;
    // An opening keyboard or a growing answer must not cover the question.
    final squeezed = height != null && metrics.viewportDimension < height!;
    height = metrics.viewportDimension;
    if (scroll.hasClients &&
        metrics.extentAfter > 0 &&
        (following || (squeezed && widget.answering.hasFocus))) {
      scroll.jumpTo(scroll.position.maxScrollExtent);
    }
    _mark();
    return false;
  }

  void _mark() {
    if (!mounted || !scroll.hasClients) return;
    final next = scroll.position.extentAfter > 24;
    if (next != more) setState(() => more = next);
  }

  bool _scrolled(ScrollUpdateNotification notice) {
    if (notice.metrics.axis != Axis.vertical) return false;
    if (notice.scrollDelta != 0) {
      following =
          notice.metrics.extentBefore > 0 && notice.metrics.extentAfter < 24;
    }
    _mark();
    return false;
  }

  void _toEnd() {
    final end = scroll.position.maxScrollExtent;
    if (MediaQuery.disableAnimationsOf(context)) {
      scroll.jumpTo(end);
    } else {
      scroll.animateTo(
        end,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    final turn = widget.turn;
    return LayoutBuilder(
      builder: (context, box) {
        final roomy = isRoomy(box.maxWidth);
        // Keep a conversation on one measure even as the index moves in.
        // On wide spreads the margin leaves more room for diagrams.
        final margin =
            box.maxWidth >= 820 &&
            turn.request.length <= 160 &&
            (widget.illustration != null || widget.question != null);
        final side = pageEdge(box.maxWidth, compact: widget.compact);
        final words = !turn.answered
            ? null
            : _Words(
                turn.request,
                picture: turn.picture,
                material: turn.material,
                size: widget.compact
                    ? 16
                    : roomy
                    ? 20
                    : 18,
              );
        final text = turn.reply.isEmpty
            ? widget.writing
                  ? const Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: WritingPencil(width: 132),
                    )
                  : const SizedBox.shrink()
            : TutorText(
                turn.reply,
                complete: widget.complete,
                size: widget.compact
                    ? 17
                    : roomy
                    ? 21
                    : 18.5,
                question: widget.compact
                    ? 22
                    : roomy
                    ? 34
                    : 27,
              );
        final art = widget.illustration;
        final panel = widget.question;
        final contextBlock = art == null
            ? text
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [art, const SizedBox(height: 18), text],
              );
        // On a laptop the illustration used to push every choice below the
        // fold. Give the diagram and the question their own columns.
        final spread = roomy && words == null && art != null && panel != null;
        final content = panel == null
            ? contextBlock
            : spread
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: contextBlock),
                  SizedBox(width: widget.compact ? 24 : 48),
                  Expanded(child: panel),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  contextBlock,
                  if (turn.reply.isNotEmpty || art != null)
                    const SizedBox(height: 18),
                  panel,
                ],
              );
        final reply = widget.readAloud == null
            ? content
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  content,
                  const SizedBox(height: 10),
                  widget.readAloud!,
                ],
              );
        final focus =
            !widget.compact &&
            art == null &&
            panel == null &&
            turn.picture == null &&
            turn.request.length < 160;
        return Stack(
          children: [
            Positioned.fill(
              child: NotificationListener<ScrollMetricsNotification>(
                onNotification: (notice) => _measured(notice.metrics),
                child: NotificationListener<ScrollUpdateNotification>(
                  onNotification: _scrolled,
                  child: Scrollbar(
                    controller: scroll,
                    child: SingleChildScrollView(
                      controller: scroll,
                      padding: EdgeInsets.fromLTRB(
                        side,
                        widget.compact
                            ? 14
                            : roomy
                            ? 56
                            : 26,
                        side,
                        widget.compact ? 14 : 34,
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: focus
                              ? math.max(0, box.maxHeight - (roomy ? 90 : 60))
                              : 0,
                        ),
                        child: AnimatedAlign(
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 480),
                          curve: Curves.easeOutCubic,
                          alignment:
                              focus &&
                                  widget.complete &&
                                  turn.reply.length < 380
                              ? const Alignment(0, -.17)
                              : Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: spread
                                  ? 1000
                                  : margin && words != null
                                  ? 880
                                  : 640,
                            ),
                            child: margin && words != null
                                ? Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      SizedBox(width: 192, child: words),
                                      const SizedBox(width: 48),
                                      Expanded(child: reply),
                                    ],
                                  )
                                : Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      if (words != null) ...[
                                        words,
                                        SizedBox(
                                          height: widget.compact ? 14 : 24,
                                        ),
                                      ],
                                      if (focus && words == null) ...[
                                        Row(
                                          children: [
                                            LessonBird(size: roomy ? 56 : 42),
                                            const SizedBox(width: 20),
                                            Flexible(
                                              child: Text(
                                                'Page ${turn.order + 1}',
                                                style: TextStyle(
                                                  fontSize: 16,
                                                  color: study.secondary,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 18),
                                      ],
                                      reply,
                                    ],
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (more) ...[
              Positioned(
                left: 2,
                right: 2,
                bottom: 0,
                height: 44,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [study.panel.withValues(alpha: 0), study.panel],
                      ),
                    ),
                  ),
                ),
              ),
              if (box.maxHeight >= 150)
                PositionedDirectional(
                  end: side - 8,
                  bottom: 6,
                  child: LessonKey(
                    onPressed: _toEnd,
                    icon: Icons.arrow_downward_rounded,
                    tooltip: 'Go to the end',
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}

/// The learner's words, in their own hand.
class _Words extends StatelessWidget {
  const _Words(this.text, {required this.size, this.picture, this.material});
  final String text;
  final String? picture, material;
  final double size;

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    return Stack(
      children: [
        PositionedDirectional(
          start: 0,
          top: 3,
          bottom: 3,
          width: 6,
          child: PenStroke(color: study.lavender, width: 3),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (picture case final shown?) LearnerPicture(shown),
              if (material case final title?) ...[
                if (picture != null) const SizedBox(height: 10),
                AddedText(title),
              ],
              if ((picture ?? material) != null && text.isNotEmpty)
                const SizedBox(height: 10),
              if (text.isNotEmpty)
                Text(
                  text,
                  style: TextStyle(
                    fontFamily: Study.hand,
                    fontSize: size,
                    height: 1.38,
                    color: study.lavender,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

final _sentence = RegExp(
  // A question at the very end may still turn out not to be the last word.
  r'[?？؟]["”’)\]]*(?=\s+\S)|[.!…。！]["”’)\]]*(?=\s|$)|\n',
);

/// The start of an unfinished [text], up to its last whole sentence.
@visibleForTesting
String settled(String text) {
  var end = 0;
  for (final match in _sentence.allMatches(text)) {
    final start = text.substring(0, match.end);
    // A displayed formula can span lines.
    if (r'$$'.allMatches(start).length.isEven) end = match.end;
  }
  return text.substring(0, end);
}

typedef _Chunk = ({int start, int end, Duration born});

/// The tutor's text. It arrives a sentence at a time, in wet ink that dries
/// in place without moving what is already there. A closing question stands
/// out from its first word: it is what the learner answers next.
class TutorText extends StatelessWidget {
  const TutorText(
    this.text, {
    super.key,
    required this.complete,
    required this.size,
    required this.question,
  });
  final String text;
  final bool complete;

  /// The reading size, and the size of a closing question.
  final double size, question;

  @override
  Widget build(BuildContext context) {
    final source = SourcedText(text, streaming: !complete);
    return source.withSources(_InkText(source.text, complete, size, question));
  }
}

class _InkText extends StatefulWidget {
  const _InkText(this.text, this.complete, this.size, this.question);
  final String text;
  final bool complete;
  final double size, question;
  @override
  State<_InkText> createState() => _TutorTextState();
}

class _TutorTextState extends State<_InkText>
    with SingleTickerProviderStateMixin {
  static const _dry = 260.0;

  late final Ticker clock = createTicker(_tick);

  /// The part of the text on the page. Taking whole sentences keeps an
  /// unfinished formula, or a question that is not one yet, off the page.
  late String shown = widget.complete ? widget.text : settled(widget.text);
  Timer? quiet;

  Duration now = Duration.zero;
  List<_Chunk> wet = [];

  @override
  void initState() {
    super.initState();
    _waitForRest();
  }

  @override
  void didUpdateWidget(_InkText old) {
    super.didUpdateWidget(old);
    if (widget.text == old.text && widget.complete == old.complete) return;
    if (widget.complete) {
      _show(widget.text);
    } else {
      final next = settled(widget.text);
      // Words that were shown early stay.
      if (next.length > shown.length || !widget.text.startsWith(shown)) {
        _show(next);
      }
    }
    _waitForRest();
  }

  /// A tutor that pauses, to look something up, has said all it will for now.
  void _waitForRest() {
    quiet?.cancel();
    if (shown.length == widget.text.length) return;
    quiet = Timer(const Duration(milliseconds: 450), () {
      setState(() => _show(widget.text));
    });
  }

  void _show(String next) {
    if (next == shown) return;
    if (MediaQuery.disableAnimationsOf(context) || !next.startsWith(shown)) {
      wet = [];
    } else {
      if (!clock.isActive) {
        now = Duration.zero;
        clock.start();
      }
      wet.add((start: _whole(next, shown.length), end: next.length, born: now));
    }
    shown = next;
  }

  @override
  void dispose() {
    quiet?.cancel();
    clock.dispose();
    super.dispose();
  }

  /// How long the ink of [chunk] takes to reach its last word.
  double _spread(_Chunk chunk) =>
      ((chunk.end - chunk.start) * 2.0).clamp(120, 700);

  void _tick(Duration elapsed) => setState(() {
    now = elapsed;
    wet.removeWhere((c) => (now - c.born).inMilliseconds > _spread(c) + _dry);
    if (wet.isEmpty) clock.stop();
  });

  /// The start of the character that [index] falls in, so a style never
  /// splits an accent or an emoji.
  static int _whole(String text, int index) => index >= text.length
      ? text.length
      : CharacterRange.at(text, index).stringBeforeLength;

  /// Where the closing question starts, or the end of the text without one.
  int get _question {
    final text = shown.trimRight();
    final start = text.lastIndexOf('\n\n');
    var from = start < 0 ? 0 : start + 2;
    // Keep equations intact. In a plain paragraph give just the final
    // question the display face, leaving its context in the reading face.
    if (!text.substring(from).contains(r'$')) {
      final sentence = text.lastIndexOf('. ');
      if (sentence >= from) from = sentence + 2;
    }
    final asks = text.endsWith('?') || text.endsWith('？') || text.endsWith('؟');
    return asks && text.length - from <= 200 ? from : shown.length;
  }

  @override
  Widget build(BuildContext context) {
    // Nothing to read yet, so the tutor is still seen writing.
    if (shown.trim().isEmpty && !widget.complete) {
      return WritingPencil(width: widget.size < 18 ? 84 : 120);
    }
    final study = Study.of(context);
    final text = shown;
    final question = _question;
    final reading = DefaultTextStyle.of(
      context,
    ).style.copyWith(fontSize: widget.size, height: 1.55, color: study.ink);
    // Long questions get a smaller size, so they stay one glance.
    final asking = study
        .title(
          text.length - question > 100
              ? widget.size + (widget.question - widget.size) * .5
              : widget.question,
        )
        .copyWith(height: 1.24, color: study.ink);
    final spans = <InlineSpan>[];
    void add(int start, int end, double dry) {
      for (final (a, b, style) in [
        (start, math.min(end, question), reading),
        (math.max(start, question), end, asking),
      ]) {
        if (a >= b) continue;
        if (a == question && a > 0 && text[a - 1] == ' ') {
          // The question stands a little apart from what leads up to it.
          spans
            ..add(TextSpan(text: '\n', style: reading))
            ..add(
              TextSpan(
                text: '\n',
                style: reading.copyWith(fontSize: widget.size * .4),
              ),
            );
        }
        spans.add(
          tutorSpan(
            text.substring(a, b),
            dry >= 1
                ? style
                : style.copyWith(
                    color: Color.lerp(
                      study.lavender,
                      study.ink,
                      dry,
                    )!.withValues(alpha: dry),
                  ),
          ),
        );
      }
    }

    add(0, wet.isEmpty ? text.length : wet.first.start, 1);
    for (final chunk in wet) {
      final age = (now - chunk.born).inMilliseconds;
      // A formula dries as one piece.
      final pieces =
          tutorFormula.hasMatch(text.substring(chunk.start, chunk.end))
          ? 1
          : ((chunk.end - chunk.start) / 6).ceil().clamp(1, 24);
      var from = chunk.start;
      for (var i = 1; i <= pieces; i++) {
        final to = i == pieces
            ? chunk.end
            : _whole(
                text,
                chunk.start + (chunk.end - chunk.start) * i ~/ pieces,
              );
        if (to <= from) continue;
        final wait = _spread(chunk) * (i - 1) / pieces;
        add(from, to, ((age - wait) / _dry).clamp(0.0, 1.0));
        from = to;
      }
    }
    return Text.rich(TextSpan(style: reading, children: spans));
  }
}

/// The page before there is a turn on it.
class OpeningPage extends StatelessWidget {
  const OpeningPage(this.text, {super.key, required this.compact});
  final String text;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final roomy = isRoomy(box.maxWidth);
        final side = pageEdge(box.maxWidth, compact: compact);
        final line = Text(
          text,
          style: study.title(
            compact
                ? 26
                : roomy
                ? 60
                : 38,
          ),
        );
        final inner = box.maxWidth - side * 2;
        // The picture takes what the words leave, and gives way entirely when
        // a keyboard is open.
        final tall = roomy ? box.maxHeight - 48 : box.maxHeight - 190;
        final double picture = math.min(
          roomy ? inner * .54 : math.min(inner, 420.0),
          tall * LessonScene.aspect,
        );
        final scene = picture < 150
            ? null
            : SizedBox(width: picture, child: const LessonScene());
        return SingleChildScrollView(
          padding: EdgeInsets.symmetric(horizontal: side),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: roomy
                ? Row(
                    children: [
                      Expanded(child: line),
                      if (scene != null) ...[const SizedBox(width: 32), scene],
                    ],
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (scene != null) ...[
                        Center(child: scene),
                        const SizedBox(height: 28),
                      ],
                      line,
                    ],
                  ),
          ),
        );
      },
    );
  }
}
