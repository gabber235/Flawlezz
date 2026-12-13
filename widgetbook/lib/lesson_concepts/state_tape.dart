// Tape, on the hard and soft state lesson. Two threads now: green from the
// learner's words to what they changed, and the stage's own ink from the
// tutor's note to the thing it points at. Before the scene exists the stage
// sets the two terms large, and the tape is already listening.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:visual_kit/visual_kit.dart';

import 'look.dart';
import 'state_lesson.dart';
import 'state_scene.dart';

const _status = {
  Turn.predict: 'Held at the crash. Listening.',
  Turn.lookBack: '7 minutes ago. Slide the tape to move through the lesson.',
};

const _prompt = {Turn.open: 'The scene is on its way. You can already talk.'};

/// Who spoke where on the visible stretch of tape: (tutor, learner).
const _spoke = {
  Turn.open: ([(.7, 1.0)], <(double, double)>[]),
  Turn.predict: ([(.2, .44)], [(.5, 1.0)]),
  Turn.half: ([(.62, 1.0)], [(.2, .56)]),
  Turn.reframe: ([(.1, .3), (.52, 1.0)], [(.36, .46)]),
  Turn.lookBack: (
    [(.02, .1), (.2, .27), (.36, .44), (.52, .6), (.7, .76), (.86, .93)],
    [(.12, .18), (.29, .34), (.46, .5), (.62, .68), (.78, .8), (.95, .99)],
  ),
};

class StateTapeFrame extends StatelessWidget {
  const StateTapeFrame(this.turn, {super.key});
  final Turn turn;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final size = box.biggest;
      return size.width > size.height
          ? _wide(context, size)
          : _tall(context, size);
    },
  );

  bool get _back => turn == Turn.lookBack;
  bool get _long => turn == Turn.half || turn == Turn.reframe;
  Voice get _voice => switch (turn) {
    Turn.predict => Voice.listening,
    Turn.lookBack => Voice.quiet,
    _ => Voice.waiting,
  };

  /// Green threads from heard words, and the tutor's own from its note.
  List<(Offset, Offset, Color)> _threads({
    required Heard? heard,
    required Offset heardAt_,
    required Offset? noteAt,
    required NetGeo geo,
    required Offset Function(Offset units) toPx,
    required Color voice,
    required Color ink,
  }) => [
    if (heard != null)
      for (final key in heard.boxes.keys)
        if ((heard.anchor(key), heardAt(key, geo)) case (
          final from?,
          final to?,
        ))
          (heardAt_ + from, toPx(to), voice),
    if ((noteAt, pointAt(turn, geo)) case (final from?, final to?))
      (from, toPx(to), ink),
  ];

  Widget _wide(BuildContext context, Size size) {
    final look = Look.of(context), p = StagePalette.of(context);
    final w = size.width, h = size.height, desk = w >= 1000;
    final m = desk ? 12.0 : 8.0, inset = desk ? 14.0 : 8.0;
    final tapeH = _back ? (desk ? 236.0 : 150.0) : (desk ? 108.0 : 80.0);
    final tape = Rect.fromLTRB(
      m + inset,
      h - m - inset - tapeH,
      w - m - inset,
      h - m - inset,
    );
    final reserve = tapeH + inset + 6;
    final clear = desk ? (_long ? 196.0 : 138.0) : (_long ? 128.0 : 78.0);
    final net = netFor(turn).clear(clear);
    final lay = StageLayout.fit(
      Size(w - 2 * m, h - 2 * m),
      compact: false,
      reserveBottom: reserve,
    );
    final geo = NetGeo(lay, net);
    Offset toPx(Offset u) => Offset(m, m) + u * lay.scale;

    final mark = desk ? 56.0 : 46.0, markBox = mark + 28;
    final keys = desk ? 42.0 : 38.0;
    final pad = desk ? 16.0 : 9.0, band = desk ? 26.0 : 20.0;
    final trackL = tape.left + 14 + (_back ? 0 : keys + 12);
    final trackR = tape.right - 12 - keys - 4 - markBox - 4;
    final trackW = trackR - trackL;
    final textL = m + (desk ? 40.0 : 22.0);

    final words = said[turn];
    final heard = words == null
        ? null
        : Heard(
            words,
            style: body(desk ? 16 : 13.5, look.ink),
            picked: (_) => body(desk ? 16 : 13.5, look.ink, w: 600),
            maxWidth: trackW,
            align: TextAlign.right,
            maxLines: desk ? 1 : 2,
          );
    final heardXY = Offset(trackL, tape.top + pad - (desk ? 2 : 3));
    final note = pointer[turn];
    final noteXY = Offset(textL, m + clear - (desk ? 44 : 38));

    return ColoredBox(
      color: look.paper,
      child: Stack(
        children: [
          Positioned.fromRect(
            rect: Rect.fromLTRB(m, m, w - m, h - m),
            child: NetStage(
              key: ValueKey(turn),
              net,
              reserveBottom: reserve,
              radius: desk ? 28 : 22,
            ),
          ),
          Positioned(
            left: textL,
            top: m + (desk ? 30 : 14),
            width: math.min(w * (desk ? .62 : .72), 720),
            height: clear - (desk ? 30 : 14) - (note == null ? 0 : 50),
            child: _Says(
              turn,
              style: display(
                desk ? 29 : 19,
                p.ink,
              ).copyWith(shadows: haloOf(p)),
              next: body(
                desk ? 16 : 13,
                p.ink.withValues(alpha: .88),
              ).copyWith(shadows: haloOf(p)),
            ),
          ),
          if (note != null)
            Positioned(left: noteXY.dx, top: noteXY.dy, child: StageNote(note)),
          if (_back)
            Positioned(
              right: m + inset,
              top: m + inset,
              child: const BackToNow(),
            ),
          Positioned.fromRect(
            rect: tape,
            child: const Glass(child: SizedBox.expand()),
          ),
          if (!_back)
            Positioned(
              left: tape.left + 14,
              top: tape.center.dy - keys / 2,
              child: RoundGlyph(Glyph.back, label: 'Look back', size: keys),
            ),
          Positioned(
            left: trackL,
            width: trackW,
            bottom: h - tape.bottom + pad,
            height: band,
            child: _Trace(turn),
          ),
          if (_back)
            Positioned(
              left: trackL,
              width: trackW,
              top: tape.top + pad - 2,
              bottom: h - tape.bottom + pad,
              child: _Strip(
                stillWidth: desk ? 128 : 100,
                gap: desk ? 14 : 10,
                band: band,
                dense: !desk,
              ),
            ),
          if (heard != null)
            Positioned(
              left: heardXY.dx,
              top: heardXY.dy,
              child: HeardText(heard, mark: look.mark),
            ),
          if (_prompt[turn] case final prompt?)
            Positioned(
              left: trackL,
              width: trackW,
              top: heardXY.dy,
              child: Text(
                prompt,
                textAlign: TextAlign.right,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: body(desk ? 16 : 13.5, look.soft),
              ),
            ),
          Positioned(
            left: trackR + 4,
            top: tape.center.dy - markBox / 2,
            child: VoiceMark(state: _voice, size: mark),
          ),
          Positioned(
            right: w - tape.right + 12,
            top: tape.center.dy - keys / 2,
            child: RoundGlyph(Glyph.keys, label: 'Type instead', size: keys),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: ThreadPainter(
                  _threads(
                    heard: heard,
                    heardAt_: heardXY,
                    noteAt: note == null ? null : noteXY + const Offset(22, 34),
                    geo: geo,
                    toPx: toPx,
                    voice: look.voice,
                    ink: p.ink,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tall(BuildContext context, Size size) {
    final look = Look.of(context), p = StagePalette.of(context);
    final w = size.width, h = size.height;
    const m = 8.0;
    final stageTop = _long ? 214.0 : 172.0;
    final tapeH = _back ? 246.0 : 92.0;
    final tape = Rect.fromLTRB(10, h - 10 - tapeH, w - 10, h - 10);
    final words = said[turn];
    final heardH = words == null && !_prompt.containsKey(turn) ? 0.0 : 86.0;
    final stageH = math.max(
      160.0,
      tape.top - stageTop - (_back ? 12 : 16 + heardH),
    );
    final note = pointer[turn];
    final net = netFor(turn).clear(note == null ? (_back ? 44 : 0) : 48);
    final lay = StageLayout.fit(Size(w - 2 * m, stageH), compact: false);
    final geo = NetGeo(lay, net);
    Offset toPx(Offset u) => Offset(m, stageTop) + u * lay.scale;

    final heardXY = Offset(18, stageTop + stageH + 14);
    final heard = words == null
        ? null
        : Heard(
            words,
            style: body(16, look.ink),
            picked: (_) => body(16, look.ink, w: 600),
            maxWidth: w - 36,
            maxLines: 3,
          );
    final noteXY = Offset(m + 10, stageTop + 10);
    const mark = 50.0, markBox = mark + 28, keys = 38.0;

    return ColoredBox(
      color: look.paper,
      child: Stack(
        children: [
          Positioned(
            left: 18,
            right: 18,
            top: 18,
            height: stageTop - 26,
            child: _Says(
              turn,
              style: display(21, look.ink),
              next: body(14, look.soft),
              lines: 4,
            ),
          ),
          Positioned(
            left: m,
            right: m,
            top: stageTop,
            height: stageH,
            child: NetStage(key: ValueKey(turn), net, radius: 22),
          ),
          if (note != null)
            Positioned(
              left: noteXY.dx,
              top: noteXY.dy,
              right: m + 10,
              child: Align(
                alignment: Alignment.topLeft,
                child: StageNote(note),
              ),
            ),
          if (_back)
            Positioned(
              right: m + 8,
              top: stageTop + 8,
              child: const BackToNow(),
            ),
          if (heard != null)
            Positioned(
              left: heardXY.dx,
              top: heardXY.dy,
              child: HeardText(heard, mark: look.mark),
            ),
          if (_prompt[turn] case final prompt?)
            Positioned(
              left: 18,
              right: 18,
              top: heardXY.dy,
              child: Text(prompt, style: body(16, look.soft)),
            ),
          Positioned.fromRect(
            rect: tape,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: look.panel,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: look.line),
              ),
            ),
          ),
          if (_back)
            Positioned(
              left: tape.left + 12,
              right: w - tape.right + 12,
              top: tape.top + 14,
              height: tapeH - 14 - markBox - 4,
              child: const _Strip(
                stillWidth: 112,
                gap: 10,
                band: 0,
                dense: true,
              ),
            ),
          if (!_back)
            Positioned(
              left: tape.left + 12,
              bottom: 10 + (92 - keys) / 2,
              child: const RoundGlyph(
                Glyph.back,
                label: 'Look back',
                size: keys,
              ),
            ),
          Positioned(
            left: tape.left + 12 + (_back ? 0 : keys + 10),
            right: w - tape.right + 12 + keys + 2 + markBox + 2,
            bottom: 10 + (92 - 24) / 2,
            height: 24,
            child: _Trace(turn),
          ),
          Positioned(
            right: w - tape.right + 12 + keys + 2,
            bottom: 10 + (92 - markBox) / 2,
            child: VoiceMark(state: _voice, size: mark),
          ),
          Positioned(
            right: w - tape.right + 12,
            bottom: 10 + (92 - keys) / 2,
            child: const RoundGlyph(
              Glyph.keys,
              label: 'Type instead',
              size: keys,
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: ThreadPainter(
                  _threads(
                    heard: heard,
                    heardAt_: heardXY,
                    noteAt: note == null ? null : noteXY + const Offset(22, 34),
                    geo: geo,
                    toPx: toPx,
                    voice: look.voice,
                    ink: p.ink,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// What the tutor says now, and the sentence after it.
class _Says extends StatelessWidget {
  const _Says(
    this.turn, {
    required this.style,
    required this.next,
    this.lines = 3,
  });
  final Turn turn;
  final TextStyle style, next;
  final int lines;

  @override
  Widget build(BuildContext context) {
    final after = tutorNext[turn] ?? _status[turn];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          flex: 3,
          child: Text(
            tutor[turn]!,
            style: style,
            maxLines: lines,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (after != null) ...[
          const SizedBox(height: 7),
          Flexible(
            flex: 2,
            child: Text(
              after,
              style: next,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ],
    );
  }
}

/// The sound on the tape: the tutor's voice quiet, the learner's in green.
class _Trace extends StatelessWidget {
  const _Trace(this.turn);
  final Turn turn;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final (tutor, learner) = _spoke[turn]!;
    return Stack(
      children: [
        Positioned.fill(
          child: Wave(color: look.faint, rest: look.line, loud: tutor),
        ),
        Positioned.fill(
          child: Wave(
            color: look.voice,
            rest: const Color(0x00000000),
            loud: learner,
          ),
        ),
      ],
    );
  }
}

/// The tape pulled back over a long lesson: a still for each state the scene
/// went through. When they do not all fit, the chosen one sits mid tape and
/// the rest run off both ends.
class _Strip extends StatelessWidget {
  const _Strip({
    required this.stillWidth,
    required this.gap,
    required this.band,
    required this.dense,
  });
  final double stillWidth, gap, band;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final n = past.length, pitch = stillWidth + gap;
        final stripW = n * pitch - gap;
        final x0 = stripW <= box.maxWidth
            ? box.maxWidth - stripW
            : box.maxWidth / 2 - (chosen * pitch + stillWidth / 2);
        return ClipRect(
          child: Stack(
            children: [
              for (final (i, state) in past.indexed)
                Positioned(
                  left: x0 + i * pitch,
                  top: 0,
                  width: stillWidth,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DecoratedBox(
                        position: DecorationPosition.foreground,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: i == chosen
                              ? Border.all(color: look.voice, width: 3)
                              : null,
                        ),
                        child: Opacity(
                          opacity: i == chosen ? 1 : .8,
                          child: NetStill(state.net, width: stillWidth),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        state.title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: body(
                          dense ? 11.5 : 12.5,
                          i == chosen ? look.ink : look.soft,
                          w: 600,
                          h: 1.28,
                        ),
                      ),
                      if (!dense)
                        Text(state.ago, style: body(12, look.faint, h: 1.3)),
                    ],
                  ),
                ),
              if (band > 0)
                Positioned(
                  left: x0 + chosen * pitch + stillWidth / 2 - 1.5,
                  bottom: 0,
                  width: 3,
                  height: band + 6,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: look.voice,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
