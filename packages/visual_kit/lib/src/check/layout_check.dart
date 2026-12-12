import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

/// The kinds of layout problem the check finds.
enum LayoutProblemKind {
  /// A row or column holds more than fits.
  overflow,

  /// Text runs past the edge of the stage.
  offStage,

  /// Text sits under the controls laid over the stage (the step bar).
  underControls,

  /// Text is cut off: more lines than allowed, or a clipping box hides part of it.
  clipped,

  /// Two pieces of text overlap.
  overlap,

  /// Something drawn later covers the text.
  hidden,

  /// The text barely stands out from what is behind it.
  lowContrast,

  /// The text is too small to read on this screen.
  tooSmall,
}

/// One problem, with a sentence the tutor can act on.
@immutable
class LayoutProblem {
  const LayoutProblem(this.kind, this.subject, this.rect, this.message);

  final LayoutProblemKind kind;

  /// What it is about, for example `text "RTT 10"`.
  final String subject;

  /// Where, in logical pixels of the stage.
  final Rect rect;
  final String message;

  @override
  String toString() => message;
}

/// What the layout check found. [toString] is the readable report sent back
/// to the tutor.
@immutable
class LayoutReport {
  const LayoutReport(this.problems, {required this.texts});

  final List<LayoutProblem> problems;

  /// How many pieces of text were checked.
  final int texts;

  bool get ok => problems.isEmpty;

  Iterable<LayoutProblem> of(LayoutProblemKind kind) =>
      problems.where((p) => p.kind == kind);

  @override
  String toString() {
    if (ok) return 'Layout check passed ($texts texts checked).';
    final n = problems.length;
    return [
      'Layout check found $n problem${n == 1 ? '' : 's'}:',
      for (final p in problems) '- ${p.message}',
    ].join('\n');
  }
}

/// Checks a rendered visual for problems that run fine but look wrong:
/// overflow, text off stage or under the controls, cut off or covered text,
/// overlapping text, low contrast and text too small to read.
///
/// [stage] is the render object of the stage, ideally a
/// [RenderRepaintBoundary] (wrap the stage in a `RepaintBoundary`): then the
/// pixels are read too, which finds covered text and low contrast. Without
/// one, only geometry is checked.
///
/// [controlsHeight] is the band at the bottom covered by controls, in
/// logical pixels. Text with an effective opacity under [fadedBelow] counts
/// as deliberately faded and is held only to the geometry rules.
Future<LayoutReport> checkLayout(
  RenderBox stage, {
  double controlsHeight = 0,
  double minContrast = 4.5,
  double minLargeContrast = 3,
  double minTextPx = 10,
  double fadedBelow = .6,
}) async {
  final texts = <_Text>[];
  final problems = <LayoutProblem>[];
  final bounds = Offset.zero & stage.size;

  void visit(RenderObject node, double opacity, Rect? clip) {
    if (node is RenderOffstage && node.offstage) return;
    var o = opacity;
    if (node is RenderOpacity) o *= node.opacity;
    if (node is RenderAnimatedOpacity) o *= node.opacity.value;
    if (o <= .02) return;

    var c = clip;
    if (node != stage && node is RenderBox && node.hasSize && _clips(node)) {
      final r = _rectIn(node, stage);
      c = c == null ? r : c.intersect(r);
    }

    if (node is RenderParagraph && node.hasSize) {
      texts.add(_Text.of(node, stage, o, c));
    }
    if (node is RenderFlex && node.hasSize) {
      _flexOverflow(node, stage, problems);
    }
    node.visitChildren((child) => visit(child, o, c));
  }

  visit(stage, 1, null);

  for (final t in texts) {
    final r = t.rect;
    // Off the stage.
    final over = [
      if (r.left < bounds.left - 1) ('left', bounds.left - r.left),
      if (r.right > bounds.right + 1) ('right', r.right - bounds.right),
      if (r.top < bounds.top - 1) ('top', bounds.top - r.top),
      if (r.bottom > bounds.bottom + 1) ('bottom', r.bottom - bounds.bottom),
    ];
    if (over.isNotEmpty) {
      final (edge, px) = over.first;
      final fix = switch (edge) {
        'left' => 'Move it right or shorten it.',
        'right' => 'Move it left or shorten it.',
        'top' => 'Move it down.',
        _ => 'Move it up.',
      };
      problems.add(
        LayoutProblem(
          LayoutProblemKind.offStage,
          t.subject,
          r,
          '${t.title} runs ${(px / t.scale).round()} units past the $edge edge of the stage. $fix',
        ),
      );
      continue;
    }
    if (controlsHeight > 0 && r.bottom > bounds.bottom - controlsHeight + 1) {
      problems.add(
        LayoutProblem(
          LayoutProblemKind.underControls,
          t.subject,
          r,
          '${t.title} sits under the step bar, which covers the bottom ${(controlsHeight / t.scale).round()} units. Keep content above layout.contentBottom.',
        ),
      );
    }
    // Cut off by its own line limit or width.
    if (t.exceededLines) {
      problems.add(
        LayoutProblem(
          LayoutProblemKind.clipped,
          t.subject,
          r,
          '${t.title} is cut off: it needs more than ${t.maxLines} line${t.maxLines == 1 ? '' : 's'} at this width. Give it more width (maxWidth) or fewer words.',
        ),
      );
    } else if (t.widthShort > .5) {
      final need = t.widthShort;
      problems.add(
        LayoutProblem(
          LayoutProblemKind.clipped,
          t.subject,
          r,
          '${t.title} needs ${need.round()} units more width than its box gives it. Give it more room or fewer words.',
        ),
      );
    }
    final clip = t.clip;
    if (clip != null && !_inside(r, clip)) {
      problems.add(
        LayoutProblem(
          LayoutProblemKind.clipped,
          t.subject,
          r,
          '${t.title} is partly hidden by a clipping box around it. Make the box bigger or move the text inside it.',
        ),
      );
    }
    // Too small on this screen.
    final px = t.fontSize * t.scale;
    if (px < minTextPx - .05) {
      problems.add(
        LayoutProblem(
          LayoutProblemKind.tooSmall,
          t.subject,
          r,
          '${t.title} is ${px.toStringAsFixed(1)} px on this screen, under the ${minTextPx.round()} px minimum. Use a larger size.',
        ),
      );
    }
  }

  // Overlapping text.
  for (var i = 0; i < texts.length; i++) {
    for (var j = i + 1; j < texts.length; j++) {
      final a = texts[i], b = texts[j];
      final x = a.inkRect.intersect(b.inkRect);
      if (x.width <= 1 || x.height <= 1) continue;
      final smaller = math.min(
        a.inkRect.width * a.inkRect.height,
        b.inkRect.width * b.inkRect.height,
      );
      if (x.width * x.height < .08 * smaller) continue;
      problems.add(
        LayoutProblem(
          LayoutProblemKind.overlap,
          '${a.subject} and ${b.subject}',
          x,
          '${a.title} and ${b.subject} overlap by ${(x.width / a.scale).round()} x ${(x.height / a.scale).round()} units. Move one of them.',
        ),
      );
    }
  }

  // Pixels: covered text and contrast.
  if (stage is RenderRepaintBoundary) {
    final image = await stage.toImage();
    final data = await image.toByteData();
    final w = image.width, h = image.height;
    image.dispose();
    if (data != null) {
      for (final t in texts) {
        if (problems.any(
          (p) => p.subject == t.subject && p.kind == LayoutProblemKind.offStage,
        )) {
          continue;
        }
        final color = t.color;
        if (color == null) continue;
        final s = _sample(
          data,
          w,
          h,
          t.inkRect.intersect(bounds),
          color.withValues(alpha: color.a * t.opacity),
        );
        if (s == null) continue;
        final faded = t.opacity < fadedBelow;
        final ratio = _contrast(s.ink, s.background);
        if (ratio >= 1.6 && s.inkShare < .02) {
          problems.add(
            LayoutProblem(
              LayoutProblemKind.hidden,
              t.subject,
              t.rect,
              '${t.title} is covered by something drawn over it. Draw it later in the Stack, or move it to a free spot.',
            ),
          );
          continue;
        }
        if (faded) continue;
        final px = t.fontSize * t.scale;
        final bold = t.weight >= 600;
        final large = px >= 24 || (bold && px >= 18.6);
        final need = large ? minLargeContrast : minContrast;
        if (ratio < need) {
          problems.add(
            LayoutProblem(
              LayoutProblemKind.lowContrast,
              t.subject,
              t.rect,
              '${t.title} has a contrast of ${ratio.toStringAsFixed(1)}:1 against what is behind it; it needs $need:1. Use the palette ink for its role, or move it onto a calmer area.',
            ),
          );
        }
      }
    }
  }

  return LayoutReport(problems, texts: texts.length);
}

/// What the check needs of one paragraph, read at once: the render tree may
/// change while the check waits for the stage's pixels.
class _Text {
  _Text._({
    required this.plain,
    required this.rect,
    required this.inkRect,
    required this.opacity,
    required this.clip,
    required this.scale,
    required this.color,
    required this.fontSize,
    required this.weight,
    required this.maxLines,
    required this.exceededLines,
    required this.widthShort,
  });

  factory _Text.of(
    RenderParagraph node,
    RenderBox stage,
    double opacity,
    Rect? clip,
  ) {
    final plain = node.text.toPlainText();
    final style = node.text.style;
    final toStage = node.getTransformTo(stage);
    final boxes = node.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: plain.length),
    );
    final rect = MatrixUtils.transformRect(toStage, Offset.zero & node.size);
    var glyphs = Offset.zero & node.size;
    if (boxes.isNotEmpty) {
      glyphs = boxes.first.toRect();
      for (final b in boxes.skip(1)) {
        glyphs = glyphs.expandToInclude(b.toRect());
      }
    }
    return _Text._(
      plain: plain,
      rect: rect,
      inkRect: MatrixUtils.transformRect(toStage, glyphs),
      opacity: opacity,
      clip: clip,
      scale: _scaleIn(node, stage),
      color: style?.color,
      fontSize: style?.fontSize ?? 14,
      weight: style?.fontWeight?.value ?? 400,
      maxLines: node.maxLines ?? 1,
      exceededLines: node.didExceedMaxLines,
      widthShort: node.softWrap
          ? 0
          : node.getMaxIntrinsicWidth(double.infinity) - node.size.width,
    );
  }

  final String plain;

  /// The paragraph's box and the box its glyphs cover, on the stage.
  final Rect rect, inkRect;
  final double opacity;
  final Rect? clip;
  final double scale;
  final Color? color;
  final double fontSize;
  final int weight, maxLines;
  final bool exceededLines;

  /// How much wider a single line text needs to be than its box.
  final double widthShort;

  String get _short {
    final s = plain.replaceAll('\n', ' ');
    return s.length > 40 ? '${s.substring(0, 37)}...' : s;
  }

  String get subject => 'text "$_short"';
  String get title => 'Text "$_short"';
}

bool _clips(RenderBox node) => switch (node) {
  RenderClipRect() ||
  RenderClipRRect() ||
  RenderClipOval() ||
  RenderClipPath() => true,
  RenderStack(clipBehavior: final c) => c != Clip.none,
  RenderFlex(clipBehavior: final c) => c != Clip.none,
  _ => false,
};

bool _inside(Rect r, Rect outer) =>
    r.left >= outer.left - 1 &&
    r.top >= outer.top - 1 &&
    r.right <= outer.right + 1 &&
    r.bottom <= outer.bottom + 1;

Rect _rectIn(RenderBox box, RenderBox stage) => MatrixUtils.transformRect(
  box.getTransformTo(stage),
  Offset.zero & box.size,
);

/// Logical pixels per local unit of [box] on the stage, rotation aside.
double _scaleIn(RenderBox box, RenderBox stage) {
  final m = box.getTransformTo(stage);
  return math.sqrt(
    (m.entry(0, 0) * m.entry(1, 1) - m.entry(0, 1) * m.entry(1, 0)).abs(),
  );
}

void _flexOverflow(RenderFlex flex, RenderBox stage, List<LayoutProblem> out) {
  var child = flex.firstChild;
  var extent = 0.0;
  final texts = <String>[];
  while (child != null) {
    final size = child.hasSize ? child.size : Size.zero;
    extent += flex.direction == Axis.horizontal ? size.width : size.height;
    _collectText(child, texts);
    child = (child.parentData! as FlexParentData).nextSibling;
  }
  final room = flex.direction == Axis.horizontal
      ? flex.size.width
      : flex.size.height;
  final by = extent - room;
  if (by <= .5) return;
  final r = _rectIn(flex, stage);
  final kind = flex.direction == Axis.horizontal ? 'Row' : 'Column';
  final holds = texts.isEmpty
      ? ''
      : ' (it holds ${texts.take(3).map((t) => '"$t"').join(', ')})';
  out.add(
    LayoutProblem(
      LayoutProblemKind.overflow,
      '$kind at ${r.topLeft.dx.round()}, ${r.topLeft.dy.round()}',
      r,
      'A $kind overflows by ${by.round()} units$holds. Give its children less room, let them wrap, or make it bigger.',
    ),
  );
}

void _collectText(RenderObject node, List<String> out) {
  if (out.length >= 3) return;
  if (node is RenderParagraph) {
    out.add(node.text.toPlainText());
    return;
  }
  node.visitChildren((c) => _collectText(c, out));
}

class _Sample {
  _Sample(this.background, this.ink, this.inkShare);
  final Color background, ink;
  final double inkShare;
}

/// Reads the pixels around and under [r]. The ring just outside the text is
/// its background; blending [text] onto it gives the colour the glyphs
/// should show; the share of pixels inside close to that colour tells
/// whether the glyphs are visible at all.
_Sample? _sample(ByteData data, int w, int h, Rect r, Color text) {
  final x0 = r.left.floor().clamp(0, w - 1), x1 = r.right.ceil().clamp(0, w);
  final y0 = r.top.floor().clamp(0, h - 1), y1 = r.bottom.ceil().clamp(0, h);
  if (x1 - x0 < 2 || y1 - y0 < 2) return null;
  (double, double, double) px(int x, int y) {
    final i = (y.clamp(0, h - 1) * w + x.clamp(0, w - 1)) * 4;
    return (
      data.getUint8(i).toDouble(),
      data.getUint8(i + 1).toDouble(),
      data.getUint8(i + 2).toDouble(),
    );
  }

  // The median of a ring just outside the text, so an object touching one
  // side of it does not count as the background.
  final rs = <double>[], gs = <double>[], bs = <double>[];
  void ring(int x, int y) {
    final (r, g, b) = px(x, y);
    rs.add(r);
    gs.add(g);
    bs.add(b);
  }

  const pad = 3;
  for (var x = x0 - pad; x < x1 + pad; x += 2) {
    ring(x, y0 - pad);
    ring(x, y1 + pad - 1);
  }
  for (var y = y0 - pad; y < y1 + pad; y += 2) {
    ring(x0 - pad, y);
    ring(x1 + pad - 1, y);
  }
  double median(List<double> v) => (v..sort())[v.length ~/ 2];
  final background = Color.fromARGB(
    255,
    median(rs).round(),
    median(gs).round(),
    median(bs).round(),
  );
  final ink = Color.lerp(background, text.withValues(alpha: 1), text.a)!;

  final ir = ink.r * 255, ig = ink.g * 255, ib = ink.b * 255;
  final reach = math.max(28.0, _distance(ink, background) * .3);
  var n = 0, inked = 0;
  final step = math.max(1, ((x1 - x0) * (y1 - y0) / 6000).floor());
  var k = 0;
  for (var y = y0; y < y1; y++) {
    for (var x = x0; x < x1; x++) {
      if (k++ % step != 0) continue;
      final (pr, pg, pb) = px(x, y);
      n++;
      final d = math.sqrt(
        (pr - ir) * (pr - ir) + (pg - ig) * (pg - ig) + (pb - ib) * (pb - ib),
      );
      if (d < reach) inked++;
    }
  }
  return _Sample(background, ink, inked / n);
}

double _distance(Color a, Color b) {
  final dr = (a.r - b.r) * 255, dg = (a.g - b.g) * 255, db = (a.b - b.b) * 255;
  return math.sqrt(dr * dr + dg * dg + db * db);
}

double _luminance(Color c) {
  double ch(double v) =>
      v <= .03928 ? v / 12.92 : math.pow((v + .055) / 1.055, 2.4).toDouble();
  return .2126 * ch(c.r) + .7152 * ch(c.g) + .0722 * ch(c.b);
}

double _contrast(Color a, Color b) {
  final la = _luminance(a), lb = _luminance(b);
  return (math.max(la, lb) + .05) / (math.min(la, lb) + .05);
}

/// Exposed for tests of the contrast rule.
@visibleForTesting
double contrastRatio(Color a, Color b) => _contrast(a, b);
