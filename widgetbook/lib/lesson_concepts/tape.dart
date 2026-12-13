// Concept "Tape": the lesson is one stage and one tape. The tape runs along
// the bottom like a recorder's: the voice mark is its head, your words print
// on it as you say them, and a thread runs from each word the tutor picked up
// to the thing it changed. Looking back is sliding the tape: the stage itself
// rewinds. There is no transcript and no plan, only time.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:visual_kit/visual_kit.dart';

import 'look.dart';
import 'moment.dart';

const _status = {
  Beat.ask: 'Held mid flight. It plays on once you have called it.',
  Beat.listen: 'Listening. Your words place the stakes as you say them.',
  Beat.reveal: 'Your stakes stay where you put them.',
  Beat.adapt: 'Heard "the Moon". The scene moved there.',
  Beat.lookBack: '6 minutes ago. Slide the tape to move through the lesson.',
};

const _prompt = 'Your turn. Say where each one lands, or drag a stake.';

/// Who spoke where on the visible stretch of tape: (tutor, learner).
const _spoke = {
  Beat.ask: ([(.56, .97)], [(.18, .34)]),
  Beat.listen: ([(.24, .46)], [(.52, 1.0)]),
  Beat.reveal: ([(.64, 1.0)], [(.16, .58)]),
  Beat.adapt: ([(.72, 1.0)], [(.46, .68)]),
  Beat.lookBack: (
    [(.05, .2), (.36, .5), (.62, .7), (.86, .96)],
    [(.22, .33), (.52, .6), (.72, .84)],
  ),
};

/// The index in [history] the tape is rewound to when looking back.
const _rewoundTo = 1;

class TapeFrame extends StatelessWidget {
  const TapeFrame(this.beat, {super.key});
  final Beat beat;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final size = box.biggest;
      return size.width > size.height
          ? _wide(context, size)
          : _tall(context, size);
    },
  );

  bool get _back => beat == Beat.lookBack;
  Said? get _said => switch (beat) {
    Beat.listen || Beat.reveal => saidPrediction,
    Beat.adapt => saidMoon,
    _ => null,
  };
  Voice get _voice => switch (beat) {
    Beat.ask => Voice.waiting,
    Beat.listen => Voice.listening,
    _ => Voice.quiet,
  };

  /// Where each picked up piece points on the stage, in stage units.
  Offset _target(int key, Field f) => key == 0
      ? f.earth + Offset(0, 30 * f.k)
      : f.stakeTop(key, f.shot.guesses[key]!) + Offset(-12 * f.k, 7 * f.k);

  List<(Offset, Offset, Color)> _threads(
    Heard heard,
    Offset origin,
    Field f,
    Offset Function(Offset units) toPx,
    Color color,
  ) => [
    for (final key in heard.boxes.keys)
      if (heard.anchor(key) case final from?)
        if (key == 0 || f.shot.guesses.containsKey(key))
          (origin + from, toPx(_target(key, f)), color),
  ];

  Widget _wide(BuildContext context, Size size) {
    final look = Look.of(context), p = StagePalette.of(context);
    final w = size.width, h = size.height, desk = w >= 1000;
    final m = desk ? 12.0 : 8.0, inset = desk ? 14.0 : 8.0;
    final tapeH = _back ? (desk ? 216.0 : 138.0) : (desk ? 108.0 : 80.0);
    final tape = Rect.fromLTRB(
      m + inset,
      h - m - inset - tapeH,
      w - m - inset,
      h - m - inset,
    );
    final reserve = tapeH + inset + 6;
    final shot = shotFor(beat).clear(desk ? 128 : 70);
    final lay = StageLayout.fit(
      Size(w - 2 * m, h - 2 * m),
      compact: false,
      reserveBottom: reserve,
    );
    final field = Field.stage(lay, shot);
    Offset toPx(Offset u) => Offset(m, m) + u * lay.scale;

    final mark = desk ? 56.0 : 46.0, markBox = mark + 28;
    final keys = desk ? 42.0 : 38.0;
    final pad = desk ? 16.0 : 9.0, band = desk ? 26.0 : 20.0;
    final trackL = tape.left + 14 + (_back ? 0 : keys + 12);
    final trackR = tape.right - 12 - keys - 4 - markBox - 4;
    final trackW = trackR - trackL;

    final said = _said;
    final heard = said == null
        ? null
        : Heard(
            said,
            style: body(
              desk ? 16 : 13.5,
              beat == Beat.reveal ? look.soft : look.ink,
            ),
            picked: (_) => body(desk ? 16 : 13.5, look.ink, w: 600),
            maxWidth: trackW,
            align: TextAlign.right,
            maxLines: desk ? 1 : 2,
          );
    final heardAt = Offset(trackL, tape.top + pad - (desk ? 2 : 3));

    return ColoredBox(
      color: look.paper,
      child: Stack(
        children: [
          Positioned.fromRect(
            rect: Rect.fromLTRB(m, m, w - m, h - m),
            child: MomentStage(
              key: ValueKey(beat),
              shot,
              reserveBottom: reserve,
              radius: desk ? 28 : 22,
            ),
          ),
          Positioned(
            left: m + (desk ? 40 : 22),
            top: m + (desk ? 30 : 16),
            width: math.min(w * (desk ? .58 : .7), 660),
            child: _TutorLine(
              beat,
              more: desk || !_back,
              style: display(
                desk ? 31 : 20,
                p.ink,
              ).copyWith(shadows: haloOf(p)),
              status: body(
                desk ? 15 : 13,
                p.ink.withValues(alpha: .86),
              ).copyWith(shadows: haloOf(p)),
            ),
          ),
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
            child: _Trace(beat),
          ),
          if (_back)
            Positioned(
              left: trackL,
              width: trackW,
              top: tape.top + pad - 2,
              bottom: h - tape.bottom + pad,
              child: _Strip(
                stillWidth: desk ? 150 : 94,
                gap: desk ? 18 : 10,
                band: band,
                dense: !desk,
              ),
            ),
          if (heard != null)
            Positioned(
              left: heardAt.dx,
              top: heardAt.dy,
              child: HeardText(heard, mark: look.mark),
            ),
          if (beat == Beat.ask)
            Positioned(
              left: trackL,
              width: trackW,
              top: heardAt.dy,
              child: Text(
                _prompt,
                textAlign: TextAlign.right,
                maxLines: 2,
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
          if (heard != null)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: ThreadPainter(
                    _threads(heard, heardAt, field, toPx, look.voice),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _tall(BuildContext context, Size size) {
    final look = Look.of(context);
    final w = size.width, h = size.height;
    const stageTop = 172.0, m = 8.0;
    final stageH = _back ? math.min(420.0, h * .5) : math.min(460.0, h * .55);
    final tapeH = _back ? 228.0 : 92.0;
    final tape = Rect.fromLTRB(10, h - 10 - tapeH, w - 10, h - 10);
    final shot = shotFor(beat);
    final lay = StageLayout.fit(Size(w - 2 * m, stageH), compact: false);
    final field = Field.stage(lay, shot);
    Offset toPx(Offset u) => const Offset(m, stageTop) + u * lay.scale;

    final said = _said;
    final heardAt = Offset(18, stageTop + stageH + 16);
    final heard = said == null
        ? null
        : Heard(
            said,
            style: body(16, beat == Beat.reveal ? look.soft : look.ink),
            picked: (_) => body(16, look.ink, w: 600),
            maxWidth: w - 36,
            maxLines: 4,
          );
    const mark = 50.0, markBox = mark + 28, keys = 38.0;

    return ColoredBox(
      color: look.paper,
      child: Stack(
        children: [
          Positioned(
            left: 18,
            right: 18,
            top: 18,
            height: stageTop - 24,
            child: _TutorLine(
              beat,
              style: display(22, look.ink),
              status: body(13.5, look.soft),
              lines: 4,
            ),
          ),
          Positioned(
            left: m,
            right: m,
            top: stageTop,
            height: stageH,
            child: MomentStage(key: ValueKey(beat), shot, radius: 22),
          ),
          if (_back)
            Positioned(
              right: m + 8,
              top: stageTop + 8,
              child: const BackToNow(),
            ),
          if (heard != null)
            Positioned(
              left: heardAt.dx,
              top: heardAt.dy,
              child: HeardText(heard, mark: look.mark),
            ),
          if (beat == Beat.ask)
            Positioned(
              left: 18,
              right: 18,
              top: heardAt.dy,
              child: Text(_prompt, style: body(16, look.soft)),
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
            child: _Trace(beat),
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
          if (heard != null)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: ThreadPainter(
                    _threads(heard, heardAt, field, toPx, look.voice),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The one sentence the tutor says now, and under it what the scene is doing.
class _TutorLine extends StatelessWidget {
  const _TutorLine(
    this.beat, {
    required this.style,
    required this.status,
    this.lines = 3,
    this.more = true,
  });
  final Beat beat;
  final TextStyle style, status;
  final int lines;

  /// Whether the second line shows; a short phone drops it when looking back.
  final bool more;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      // Flexible, so a wider system font shortens the text instead of
      // running out of the space the layout gives it.
      Flexible(
        flex: 3,
        child: Text(
          tutorLine[beat]!,
          style: style,
          maxLines: lines,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      if (more) const SizedBox(height: 7),
      if (more)
        Flexible(
          child: Text(
            tutorMore[beat] ?? _status[beat]!,
            style: status,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
    ],
  );
}

/// The sound on the tape: the tutor's voice quiet, the learner's in green.
class _Trace extends StatelessWidget {
  const _Trace(this.beat);
  final Beat beat;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final (tutor, learner) = _spoke[beat]!;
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

/// The tape pulled back: a still for each thing that happened, the one the
/// stage shows now ringed in green. It only ever holds the past.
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
        final n = history.length, pitch = stillWidth + gap;
        final stripW = n * pitch - gap;
        // Right aligned when it fits; else the chosen still sits mid tape.
        final x0 = stripW <= box.maxWidth
            ? box.maxWidth - stripW
            : box.maxWidth / 2 - (_rewoundTo * pitch + stillWidth / 2);
        return ClipRect(
          child: Stack(
            children: [
              for (final (i, past) in history.indexed)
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
                          border: i == _rewoundTo
                              ? Border.all(color: look.voice, width: 3)
                              : null,
                        ),
                        child: Opacity(
                          opacity: i == _rewoundTo ? 1 : .8,
                          child: Still(past.shot, width: stillWidth),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        past.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: body(
                          dense ? 11.5 : 13,
                          i == _rewoundTo ? look.ink : look.soft,
                          w: 600,
                          h: 1.28,
                        ),
                      ),
                      if (!dense)
                        Text(past.ago, style: body(12, look.faint, h: 1.3)),
                    ],
                  ),
                ),
              // The play head, down through the sound.
              if (band > 0)
                Positioned(
                  left: x0 + _rewoundTo * pitch + stillWidth / 2 - 1.5,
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
