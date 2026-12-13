// Parts the screens share, all in the Blend look: the stage that keeps its
// scene readable on a tall screen, the voice strip, the threads layer and a
// plain button. Green stays reserved for voice.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../lesson_concepts/look.dart';
import '../lesson_concepts/state_blend.dart';
import '../lesson_concepts/state_scene.dart';

/// A full stage. The kit sizes a scene from the stage's height alone, which
/// sets a tall and narrow stage far too large, so there the stage is laid out
/// larger than its box and scaled down to it.
class FitStage extends StatelessWidget {
  const FitStage(
    this.net, {
    super.key,
    this.clear = 0,
    this.reserve = 0,
    this.radius = 24,
  });
  final Net net;
  final double clear, reserve, radius;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final size = box.biggest;
      final fit = size.height > size.width ? 2 / 3 : 1.0;
      return FittedBox(
        fit: BoxFit.fill,
        child: SizedBox.fromSize(
          size: size / fit,
          child: NetStage(
            net.clear(clear / fit),
            reserveBottom: reserve / fit,
            radius: radius / fit,
          ),
        ),
      );
    },
  );
}

/// The layer threads are drawn on, above everything they connect.
class Threads extends StatelessWidget {
  const Threads(this.threads, {super.key});
  final List<Thread> threads;

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: IgnorePointer(
      child: CustomPaint(painter: FadeThreadPainter(threads)),
    ),
  );
}

/// The voice strip: what was heard or typed, the sound of it, the voice mark
/// and typing as the backup. Its text sits at [textAt], so a thread can
/// start at a word.
class VoiceStrip extends StatelessWidget {
  const VoiceStrip({
    super.key,
    this.heard,
    this.prompt,
    this.typed,
    this.caption,
    this.voice = Voice.waiting,
    this.progress,
    this.leading,
    this.glass = true,
    this.tutor = const [],
    this.learner = const [],
    this.dense = false,
  });

  final Heard? heard;
  final String? prompt, typed, caption;
  final Voice voice;

  /// How far the voice model's download is, when it is not there yet.
  final double? progress;
  final Widget? leading;
  final bool glass, dense;
  final List<(double, double)> tutor, learner;

  static const _pad = 14.0, _keys = 38.0;
  static double _mark(bool dense) => dense ? 40 : 46;
  static double _right(bool dense) => 8 + _mark(dense) + 28 + 2 + _keys + 12;

  static const textAt = Offset(_pad + 2, 10);
  static double textWidth(double width, {bool dense = false}) =>
      width - _pad - 2 - _right(dense);
  static double heightFor(
    double text, {
    bool leading = false,
    bool dense = false,
  }) =>
      math.max(_mark(dense) + 28 + 8, 10 + text + 8 + (leading ? 36 : 22) + 10);
  static TextStyle style(
    Look look, {
    bool dense = false,
    bool picked = false,
  }) => body(dense ? 14 : 15.5, look.ink, w: picked ? 600 : 400);

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final mark = _mark(dense);
    return LayoutBuilder(
      builder: (context, box) {
        final h = box.maxHeight, textW = textWidth(box.maxWidth, dense: dense);
        return Stack(
          children: [
            Positioned.fill(
              child: glass
                  ? const Glass(radius: 24, child: SizedBox.expand())
                  : DecoratedBox(decoration: chunk(look, radius: 24, depth: 5)),
            ),
            if (heard case final heard?)
              Positioned(
                left: textAt.dx,
                top: textAt.dy,
                child: HeardText(heard, mark: look.mark),
              )
            else
              Positioned(
                left: textAt.dx,
                top: textAt.dy,
                width: textW,
                child: typed != null
                    ? Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(text: typed),
                            TextSpan(
                              text: '|',
                              style: TextStyle(color: look.faint),
                            ),
                          ],
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: style(look, dense: dense),
                      )
                    : Text(
                        prompt ?? '',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: style(
                          look,
                          dense: dense,
                        ).copyWith(color: look.soft),
                      ),
              ),
            Positioned(
              left: _pad,
              right: _right(dense),
              bottom: 10,
              height: leading == null ? 22 : 36,
              child: Row(
                children: [
                  if (leading case final leading?) ...[
                    leading,
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: caption != null
                        ? Text(
                            caption!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: body(12.5, look.faint, h: 1.2),
                          )
                        : SizedBox(
                            height: 22,
                            child: Stack(
                              children: [
                                Positioned.fill(
                                  child: Wave(
                                    color: look.faint,
                                    rest: look.line,
                                    loud: tutor,
                                  ),
                                ),
                                Positioned.fill(
                                  child: Wave(
                                    color: look.voice,
                                    rest: const Color(0x00000000),
                                    loud: learner,
                                  ),
                                ),
                              ],
                            ),
                          ),
                  ),
                ],
              ),
            ),
            Positioned(
              right: 12 + _keys + 2,
              top: (h - mark - 28) / 2,
              child: progress == null
                  ? VoiceMark(state: voice, size: mark)
                  : _Downloading(progress!, size: mark),
            ),
            Positioned(
              right: 12,
              top: (h - _keys) / 2,
              child: const RoundGlyph(
                Glyph.keys,
                label: 'Type instead',
                size: _keys,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The voice mark before there is a voice: a ring that fills as the model
/// comes down.
class _Downloading extends StatelessWidget {
  const _Downloading(this.progress, {required this.size});
  final double progress, size;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Semantics(
      label: 'Voice model, ${(progress * 100).round()} percent downloaded',
      child: SizedBox.square(
        dimension: size + 28,
        child: Center(
          child: SizedBox.square(
            dimension: size,
            child: CustomPaint(
              painter: _RingPainter(progress, look.line, look.voice),
              child: Center(
                child: GlyphMark(
                  Glyph.mic,
                  color: look.faint,
                  size: size * .44,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.progress, this.track, this.color);
  final double progress;
  final Color track, color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(2);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawArc(rect, 0, math.pi * 2, false, line..color = track)
      ..drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * progress,
        false,
        line..color = color,
      );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.color != color;
}

/// The one plain button: ink on paper, or an outline when it is the lesser
/// choice.
class InkButton extends StatelessWidget {
  const InkButton(
    this.label, {
    super.key,
    this.glyph,
    this.quiet = false,
    this.dense = false,
    this.color,
  });
  final String label;
  final Glyph? glyph;
  final bool quiet, dense;

  /// The fill; ink by default.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final fill = color ?? look.ink;
    final on = quiet
        ? look.ink
        : (fill.computeLuminance() > .45
              ? const Color(0xFF1F1A3D)
              : const Color(0xFFFFFFFF));
    return Semantics(
      button: true,
      label: label,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: dense ? 13 : 18,
          vertical: dense ? 7 : 10,
        ),
        decoration: chunk(
          look,
          color: quiet ? look.panel : fill,
          edge: quiet
              ? look.edge
              : Color.lerp(fill, const Color(0xFF000000), .35),
          border: quiet ? look.ink : null,
          radius: 999,
          depth: dense ? 3 : 4,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (glyph case final glyph?) ...[
              GlyphMark(glyph, color: on, size: dense ? 13 : 15),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: body(dense ? 13.5 : 15, on, w: 650, h: 1.15),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
