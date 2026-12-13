// What the lesson concepts share around the stage: the colours of the screen
// itself, the type, the voice mark, the heard words and a few drawn glyphs.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:visual_kit/visual_kit.dart';

import 'moment.dart';

/// The colours of the screen around the stage. Spruce ink on mist paper by
/// day, pale ink on deep pine at night, and one green that always means
/// voice. No indigo, gold or lavender: those belong to the stage art.
@immutable
class Look {
  const Look._({
    required this.night,
    required this.paper,
    required this.panel,
    required this.ink,
    required this.soft,
    required this.faint,
    required this.line,
    required this.voice,
    required this.onVoice,
    required this.mark,
    required this.glass,
  });

  final bool night;

  /// The page, and a raised surface on it.
  final Color paper, panel;

  /// Text: main, secondary, quiet.
  final Color ink, soft, faint;
  final Color line;

  /// Voice: the mark, what is listening, what was picked up.
  final Color voice, onVoice;

  /// The highlighter over words the tutor picked up.
  final Color mark;

  /// A see through surface laid over the stage.
  final Color glass;

  static const dark = Look._(
    night: true,
    paper: Color(0xFF0A1719),
    panel: Color(0xFF12272B),
    ink: Color(0xFFEDF3EF),
    soft: Color(0xFFB7C8C2),
    faint: Color(0xFF86A098),
    line: Color(0x26FFFFFF),
    voice: Color(0xFF4FE3B8),
    onVoice: Color(0xFF052A20),
    mark: Color(0x524FE3B8),
    glass: Color(0xB80A1719),
  );

  static const light = Look._(
    night: false,
    paper: Color(0xFFF2F5F1),
    panel: Color(0xFFFFFFFF),
    ink: Color(0xFF10231F),
    soft: Color(0xFF3A504A),
    faint: Color(0xFF586C66),
    line: Color(0x2410231F),
    voice: Color(0xFF087F60),
    onVoice: Color(0xFFFFFFFF),
    mark: Color(0xB3CDF27A),
    glass: Color(0xC7FFFFFF),
  );

  static Look of(BuildContext context) =>
      StagePalette.of(context).isNight ? dark : light;
}

const _fallback = [
  'packages/visual_kit/NotoSansFallback',
  'packages/visual_kit/NotoSansMath',
];

TextStyle _type(String family, double size, Color color, double w, double h) =>
    TextStyle(
      // Not inherited: inside a stage the kit's package would be put in
      // front of the family name.
      inherit: false,
      fontFamily: family,
      fontFamilyFallback: _fallback,
      fontSize: size,
      color: color,
      fontWeight: FontWeight.values[(w / 100).round().clamp(1, 9) - 1],
      fontVariations: [ui.FontVariation('wght', w)],
      height: h,
      decoration: TextDecoration.none,
    );

/// Bricolage Grotesque: the tutor's line where it is set large.
TextStyle display(
  double size,
  Color color, {
  double w = 600,
  double h = 1.16,
}) => _type('BricolageGrotesque', size, color, w, h);

/// Atkinson Hyperlegible Next: everything read at text size.
TextStyle body(double size, Color color, {double w = 400, double h = 1.42}) =>
    _type('AtkinsonHyperlegibleNext', size, color, w, h);

/// Shantell Sans: the learner's own words, as if jotted down.
TextStyle hand(double size, Color color, {double w = 500, double h = 1.36}) =>
    _type('ShantellSans', size, color, w, h);

/// Soft light behind text set straight on the stage.
List<Shadow> haloOf(StagePalette p) => [
  Shadow(color: p.halo, blurRadius: 12),
  Shadow(color: p.halo.withValues(alpha: p.halo.a * .7), blurRadius: 3),
];

/// The learner's words, laid out so the picked up pieces can be found: each
/// gets a highlight, and its box is where a thread to the stage starts.
class Heard {
  Heard(
    Said said, {
    required TextStyle style,
    required double maxWidth,
    TextStyle Function(int key)? picked,
    TextAlign align = TextAlign.left,
    int? maxLines,
  }) {
    var at = 0;
    final spans = <TextSpan>[], ranges = <int, (int, int)>{};
    for (final (text, key) in said) {
      if (key != null) ranges[key] = (at, at + text.length);
      spans.add(
        TextSpan(text: text, style: key == null ? null : picked?.call(key)),
      );
      at += text.length;
    }
    painter = TextPainter(
      text: TextSpan(style: style, children: spans),
      textDirection: TextDirection.ltr,
      textAlign: align,
      maxLines: maxLines,
      ellipsis: maxLines == null ? null : '…',
    )..layout(minWidth: maxWidth, maxWidth: maxWidth);
    for (final MapEntry(key: k, value: (a, b)) in ranges.entries) {
      boxes[k] = [
        for (final box in painter.getBoxesForSelection(
          TextSelection(baseOffset: a, extentOffset: b),
        ))
          box.toRect(),
      ];
    }
  }

  late final TextPainter painter;

  /// The line boxes of each picked up piece, by its key.
  final Map<int, List<Rect>> boxes = {};
  Size get size => painter.size;

  /// Where a thread leaves the piece [key]: the middle of its top edge.
  Offset? anchor(int key) {
    final b = boxes[key];
    return b == null || b.isEmpty ? null : b.first.topCenter;
  }
}

/// Paints [heard] with a highlight under each picked up piece.
class HeardText extends StatelessWidget {
  const HeardText(this.heard, {super.key, required this.mark});
  final Heard heard;
  final Color mark;

  @override
  Widget build(BuildContext context) => Semantics(
    label: heard.painter.text?.toPlainText(),
    child: CustomPaint(size: heard.size, painter: _HeardPainter(heard, mark)),
  );
}

class _HeardPainter extends CustomPainter {
  _HeardPainter(this.heard, this.mark);
  final Heard heard;
  final Color mark;

  @override
  void paint(Canvas canvas, Size size) {
    for (final b in heard.boxes.values.expand((x) => x)) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            b.left - 2,
            b.top + b.height * .16,
            b.right + 2,
            b.bottom,
          ),
          const Radius.circular(4),
        ),
        Paint()..color = mark,
      );
    }
    heard.painter.paint(canvas, Offset.zero);
  }

  @override
  bool shouldRepaint(_HeardPainter old) => old.heard != heard;
}

/// Threads from picked up words to the things they changed on the stage.
class ThreadPainter extends CustomPainter {
  ThreadPainter(this.threads);

  /// From a word, to a thing, in a colour.
  final List<(Offset, Offset, Color)> threads;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (from, to, color) in threads) {
      // Leaves and arrives upright, whichever end is higher.
      final bend = (to.dy - from.dy) * .45;
      canvas.drawPath(
        Path()
          ..moveTo(from.dx, from.dy)
          ..cubicTo(from.dx, from.dy + bend, to.dx, to.dy - bend, to.dx, to.dy),
        Paint()
          ..color = color.withValues(alpha: .85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round,
      );
      canvas
        ..drawCircle(from, 3, Paint()..color = color)
        ..drawCircle(to, 4.5, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(ThreadPainter old) => true;
}

enum Glyph { mic, keys, back, hold, play, path }

/// Small drawn icons, on a 24 unit grid.
class GlyphMark extends StatelessWidget {
  const GlyphMark(this.glyph, {super.key, required this.color, this.size = 22});
  final Glyph glyph;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _GlyphPainter(glyph, color)),
  );
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.glyph, this.color);
  final Glyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final fill = Paint()..color = color;
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    switch (glyph) {
      case Glyph.mic:
        canvas
          ..drawRRect(
            RRect.fromLTRBR(8.6, 2.6, 15.4, 14, const Radius.circular(3.4)),
            fill,
          )
          ..drawArc(
            const Rect.fromLTRB(5.2, 4.6, 18.8, 17.6),
            .12 * math.pi,
            .76 * math.pi,
            false,
            line,
          )
          ..drawLine(const Offset(12, 17.8), const Offset(12, 21), line);
      case Glyph.keys:
        canvas.drawRRect(
          RRect.fromLTRBR(2.6, 6, 21.4, 18, const Radius.circular(3)),
          line,
        );
        for (final x in [6.6, 10.2, 13.8, 17.4]) {
          canvas.drawCircle(Offset(x, 10.2), 1.1, fill);
        }
        canvas.drawLine(const Offset(8, 14.4), const Offset(16, 14.4), line);
      case Glyph.back:
        canvas
          ..drawArc(
            const Rect.fromLTRB(5, 5, 19, 19),
            math.pi * 1.25,
            math.pi * 1.6,
            false,
            line,
          )
          ..drawPath(
            Path()
              ..moveTo(4.6, 4)
              ..lineTo(4.6, 8.6)
              ..lineTo(9.2, 8.6),
            line,
          );
      case Glyph.hold:
        for (final x in [8.2, 13.2]) {
          canvas.drawRRect(
            RRect.fromLTRBR(x, 5.5, x + 3, 18.5, const Radius.circular(1.4)),
            fill,
          );
        }
      case Glyph.play:
        canvas.drawPath(
          Path()
            ..moveTo(8, 5)
            ..lineTo(19, 12)
            ..lineTo(8, 19)
            ..close(),
          fill,
        );
      case Glyph.path:
        canvas.drawPath(
          Path()
            ..moveTo(4, 18)
            ..cubicTo(9, 18, 8, 11, 12, 11)
            ..cubicTo(16, 11, 15, 6, 20, 6),
          line..strokeWidth = 2,
        );
        for (final o in const [Offset(4, 18), Offset(12, 11), Offset(20, 6)]) {
          canvas.drawCircle(o, 2.4, fill);
        }
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.color != color;
}

/// A sound trace: quiet bars that swell where someone spoke.
class Wave extends StatelessWidget {
  const Wave({
    super.key,
    required this.color,
    this.seed = 1,
    this.loud = const [(0.0, 1.0)],
    this.rest,
  });
  final Color color;
  final int seed;

  /// Stretches (fractions of the width) where there was speech.
  final List<(double, double)> loud;

  /// The colour of the silence between; a faded [color] by default.
  final Color? rest;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.infinite,
    painter: _WavePainter(
      color,
      rest ?? color.withValues(alpha: .3),
      seed,
      loud,
    ),
  );
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.color, this.rest, this.seed, this.loud);
  final Color color, rest;
  final int seed;
  final List<(double, double)> loud;

  @override
  void paint(Canvas canvas, Size size) {
    const gap = 5.0;
    final rnd = math.Random(seed), mid = size.height / 2;
    final n = (size.width / gap).floor();
    for (var i = 0; i < n; i++) {
      final f = i / n, r = rnd.nextDouble();
      final on = loud.any((s) => f >= s.$1 && f <= s.$2);
      final amp = on
          ? (.25 + .75 * r * (.6 + .4 * math.sin(i * .7))).abs()
          : .06;
      final h = math.max(2.0, size.height * amp);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(i * gap + gap / 2, mid),
            width: 2.6,
            height: h,
          ),
          const Radius.circular(1.3),
        ),
        Paint()..color = on ? color : rest,
      );
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.color != color || old.seed != seed || old.loud != loud;
}

/// What the voice is doing.
enum Voice {
  /// The tutor waits for the learner: one calm ring.
  waiting,

  /// The learner is talking: two live rings.
  listening,

  /// The tutor talks or the scene plays: no ring.
  quiet,
}

/// The voice mark: the one round green thing on the screen. It is the
/// microphone, and its rings say whether it hears you.
class VoiceMark extends StatelessWidget {
  const VoiceMark({super.key, required this.state, this.size = 56});
  final Voice state;
  final double size;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final rings = switch (state) {
      Voice.listening => 2,
      Voice.waiting => 1,
      Voice.quiet => 0,
    };
    return Semantics(
      button: true,
      label: switch (state) {
        Voice.listening => 'Listening. Tap to stop',
        Voice.waiting => 'Your turn. Tap to talk',
        Voice.quiet => 'Tap to talk',
      },
      child: SizedBox.square(
        dimension: size + 28,
        child: Stack(
          alignment: Alignment.center,
          children: [
            for (var i = rings; i > 0; i--)
              Container(
                width: size + 14.0 * i,
                height: size + 14.0 * i,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: state == Voice.listening
                      ? look.voice.withValues(alpha: .34 / i)
                      : null,
                  border: state == Voice.waiting
                      ? Border.all(color: look.voice, width: 2)
                      : null,
                ),
              ),
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: look.voice,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF000000).withValues(alpha: .22),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Center(
                child: GlyphMark(
                  Glyph.mic,
                  color: look.onVoice,
                  size: size * .46,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A see through surface over the stage.
class Glass extends StatelessWidget {
  const Glass({super.key, required this.child, this.radius = 22, this.color});
  final Widget child;
  final double radius;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color ?? look.glass,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: look.line),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// A round quiet button with a glyph: type instead, look back.
class RoundGlyph extends StatelessWidget {
  const RoundGlyph(
    this.glyph, {
    super.key,
    required this.label,
    this.size = 42,
    this.glass = false,
  });
  final Glyph glyph;
  final String label;
  final double size;
  final bool glass;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final mark = Center(
      child: GlyphMark(glyph, color: look.ink, size: size * .5),
    );
    return Semantics(
      button: true,
      label: label,
      child: SizedBox.square(
        dimension: size,
        child: glass
            ? Glass(radius: size / 2, child: mark)
            : DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: look.line, width: 1.5),
                ),
                child: mark,
              ),
      ),
    );
  }
}

/// A small still of an earlier moment.
class Still extends StatelessWidget {
  const Still(this.shot, {super.key, required this.width, this.radius = 10});
  final Shot shot;
  final double width, radius;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: width * .62,
    child: IgnorePointer(
      child: MomentStage(shot, compact: true, radius: radius),
    ),
  );
}

/// Leaves an earlier moment: the stage returns to where the lesson is.
class BackToNow extends StatelessWidget {
  const BackToNow({super.key});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Semantics(
      button: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: look.voice,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 9, 16, 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              GlyphMark(Glyph.play, color: look.onVoice, size: 16),
              const SizedBox(width: 6),
              Text(
                'Back to now',
                style: body(14.5, look.onVoice, w: 600, h: 1.2),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A short note laid on the stage: what the scene is doing.
class StageNote extends StatelessWidget {
  const StageNote(this.text, {super.key, this.glyph});
  final String text;
  final Glyph? glyph;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Glass(
      radius: 18,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(11, 8, 14, 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (glyph != null) ...[
              GlyphMark(glyph!, color: look.ink, size: 16),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: body(14, look.ink, w: 500, h: 1.2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
