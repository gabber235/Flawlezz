// Turns a scene's data into marks in scene units: gives each part a region,
// places things, routes links, and places every label where it covers
// nothing else. Text is never turned, so it can never be upside down.

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../stage/palette.dart';
import '../stage/place.dart';
import '../stage/stage.dart';
import 'marks.dart';
import 'model.dart' as m;
import '../library/entry.dart';
import '../library/paint.dart';
import 'props.dart';

/// A place the learner can take hold of.
class Handle {
  Handle(
    this.id,
    this.input,
    this.at,
    this.radius, {
    this.lineTo,
    this.hint,
    this.hintAt,
  });
  final String id, input;
  final Offset at;
  final double radius;

  /// The quiet hint shown until the first grab, and where its centre goes:
  /// placed like any label, clear of everything else.
  final String? hint;
  final Offset? hintAt;

  /// For a slider: the track's far end; [at] is the knob.
  final (Offset, Offset)? lineTo;
}

/// A scene ready to draw.
class Resolved {
  Resolved(this.marks, this.texts, this.handles, this.issues);
  final List<Mark> marks;
  final List<TextMark> texts;
  final List<Handle> handles;

  /// Layout problems the kit could not avoid, in words a tutor can act on.
  final List<String> issues;

  /// Where each grabbable thing is: what the kit samples to follow a drag.
  Offset? handleOf(String id) {
    for (final h in handles) {
      if (h.id == id) return h.at;
    }
    return null;
  }
}

/// What stays the same for every step of a visual, so parts keep their
/// scale between steps.
class ResolveContext {
  ResolveContext({
    required this.visual,
    required this.layout,
    required this.values,
    this.extents = const {},
    this.barMax = const {},
    Library? library,
  }) : library = library ?? Library.empty;
  final m.Visual visual;

  /// Where `Subject`s find their drawings.
  final Library library;
  final StageLayout layout;
  final Map<String, double> values;

  /// The union, over all steps, of each diagram part's extent in its own
  /// units, by part index.
  final Map<int, Rect> extents;

  /// The tallest bar over all steps, by part index.
  final Map<int, double> barMax;
}

final _measured = <String, Size>{};

/// The type of boards: a step larger than the hand built scenes, so labels
/// read comfortably on a phone held sideways.
double roleSize(TextRole role) => switch (role) {
  TextRole.caption => 25,
  TextRole.big => 36,
  TextRole.value => 20,
  TextRole.label => 17,
  TextRole.note => 15,
};

TextStyle roleStyle(TextRole role, [double scale = 1]) => switch (role) {
  TextRole.caption => StageType.caption,
  TextRole.big => StageType.big,
  TextRole.value => StageType.value,
  TextRole.label => StageType.label,
  TextRole.note => StageType.note,
}.copyWith(fontSize: roleSize(role) * scale);

/// The size [text] takes in [role], wrapped at [maxWidth].
Size measureText(
  String text,
  TextRole role, {
  double? maxWidth,
  int maxLines = 1,
  double scale = 1,
}) {
  final key = '$role|$scale|$maxWidth|$maxLines|$text';
  return _measured.putIfAbsent(key, () {
    final tp = TextPainter(
      text: TextSpan(text: text, style: roleStyle(role, scale)),
      textDirection: TextDirection.ltr,
      maxLines: maxLines,
    )..layout(maxWidth: maxWidth ?? double.infinity);
    final s = tp.size;
    tp.dispose();
    return s;
  });
}

/// Formats a value for a readout: whole numbers without decimals, others
/// with up to two.
String formatValue(Object v, String unit) {
  var s = switch (v) {
    int i => '$i',
    double d when d == d.roundToDouble() && d.abs() < 1e9 => '${d.toInt()}',
    double d when d.abs() >= 100 => d.toStringAsFixed(0),
    double d when d.abs() >= 10 => d.toStringAsFixed(1),
    double d => d.toStringAsFixed(2),
    _ => '$v',
  };
  if (s.contains('.')) s = s.replaceFirst(RegExp(r'\.?0+$'), '');
  if (unit.isEmpty) return s;
  return unit == '°' || unit == '%' ? '$s$unit' : '$s $unit';
}

/// The extent of a diagram's things in its own units.
Rect diagramExtent(m.Diagram d) {
  final pos = diagramPositions(d);
  Rect? r;
  for (final t in d.things) {
    final p = pos[t.id]!;
    final (hw, hh) = t is m.Blob ? (t.w / 2, t.h / 2) : (0.0, 0.0);
    final b = Rect.fromLTRB(p.dx - hw, p.dy - hh, p.dx + hw, p.dy + hh);
    r = r == null ? b : r.expandToInclude(b);
  }
  return r ?? Rect.zero;
}

/// The thing a link end belongs to: `'heart.aorta'` is the anchor `aorta`
/// of the subject `heart`.
String ownerOf(String end) {
  final dot = end.indexOf('.');
  return dot < 0 ? end : end.substring(0, dot);
}

/// The subject a diagram is about: the biggest one, a subject left unsized
/// counting as hero sized, the first on a tie.
m.Subject? heroOf(m.Diagram d) {
  m.Subject? hero;
  for (final s in d.things.whereType<m.Subject>()) {
    if (hero == null || (s.size ?? _heroSize) > (hero.size ?? _heroSize)) {
      hero = s;
    }
  }
  return hero;
}

const _heroSize = 3.0;

/// A subject's size: its own, or the kit's default for the hero and for the
/// other subjects of [d].
double subjectSize(m.Diagram d, m.Subject s) =>
    s.size ?? (identical(s, heroOf(d)) ? _heroSize : 1.4);

/// Where each thing of a diagram sits, in the diagram's units: its own `at`,
/// or a place worked out from the links by the diagram's layout. A diagram
/// with a subject composes around it: the hero sits in the middle (or at its
/// own `at`) and the things without an `at` stand in columns either side of
/// it, so the subject reads as the picture and the rest as its labels.
Map<String, Offset> diagramPositions(m.Diagram d) {
  if (d.things.every((t) => t.at != null)) {
    return {for (final t in d.things) t.id: Offset(t.at!.x, t.at!.y)};
  }
  final hero = heroOf(d);
  if (hero != null) {
    final mid = hero.at == null ? Offset.zero : Offset(hero.at!.x, hero.at!.y);
    final out = {
      for (final t in d.things)
        if (t.at != null) t.id: Offset(t.at!.x, t.at!.y),
    };
    out[hero.id] = mid;
    final rest = [
      for (final t in d.things)
        if (!out.containsKey(t.id)) t.id,
    ];
    // The right column fills first, so a single thing reads after the hero.
    final right = [for (var i = 0; i < rest.length; i += 2) rest[i]];
    final left = [for (var i = 1; i < rest.length; i += 2) rest[i]];
    // Columns clear the hero by its size: a size 3 hero is about 1.6 units
    // wide once the diagram is fitted to the stage.
    final half = .55 * subjectSize(d, hero);
    for (final (side, column) in [(1.0, right), (-1.0, left)]) {
      for (final (i, id) in column.indexed) {
        out[id] = mid + Offset(side * half, (i - (column.length - 1) / 2) * .9);
      }
    }
    return out;
  }
  final ids = [for (final t in d.things) t.id];
  final out = <String, Offset>{};
  switch (d.layout) {
    case 'row':
      for (final (i, id) in ids.indexed) {
        out[id] = Offset(i * 1.3, 0);
      }
    case 'ring':
      final n = ids.length;
      for (final (i, id) in ids.indexed) {
        final a = -math.pi / 2 + i * 2 * math.pi / math.max(n, 1);
        final r = math.max(1.0, n / 3.2);
        out[id] = Offset(math.cos(a) * r * 1.5, math.sin(a) * r);
      }
    default:
      final known = ids.toSet();
      final links = [
        for (final l in d.links)
          if (known.contains(ownerOf(l.from)) &&
              known.contains(ownerOf(l.to)) &&
              ownerOf(l.from) != ownerOf(l.to))
            (ownerOf(l.from), ownerOf(l.to)),
      ];
      // Drop links that close a cycle, so every thing gets a rank.
      final state = <String, int>{};
      final keep = <(String, String)>[];
      final outs = <String, List<String>>{};
      for (final (a, b) in links) {
        (outs[a] ??= []).add(b);
      }
      void visit(String v) {
        state[v] = 1;
        for (final w in outs[v] ?? const <String>[]) {
          if (state[w] == 1) continue;
          keep.add((v, w));
          if (state[w] == null) visit(w);
        }
        state[v] = 2;
      }

      for (final id in ids) {
        if (state[id] == null) visit(id);
      }
      final rank = {for (final id in ids) id: 0};
      for (var pass = 0; pass < ids.length; pass++) {
        var changed = false;
        for (final (a, b) in keep) {
          if (rank[b]! < rank[a]! + 1) {
            rank[b] = rank[a]! + 1;
            changed = true;
          }
        }
        if (!changed) break;
      }
      final layers = <int, List<String>>{};
      for (final id in ids) {
        (layers[rank[id]!] ??= []).add(id);
      }
      final order = <String, double>{};
      for (final layer in layers.values) {
        for (final (i, id) in layer.indexed) {
          order[id] = i - (layer.length - 1) / 2;
        }
      }
      // Two passes of the barycentre rule keep links from crossing.
      for (var pass = 0; pass < 2; pass++) {
        for (final k in layers.keys.toList()..sort()) {
          if (k == 0) continue;
          final layer = layers[k]!;
          double bary(String id) {
            final ins = [
              for (final (a, b) in keep)
                if (b == id) order[a]!,
            ];
            return ins.isEmpty
                ? order[id]!
                : ins.reduce((x, y) => x + y) / ins.length;
          }

          layer.sort((x, y) => bary(x).compareTo(bary(y)));
          for (final (i, id) in layer.indexed) {
            order[id] = i - (layer.length - 1) / 2;
          }
        }
      }
      final down = d.layout == 'down';
      for (final id in ids) {
        final r = rank[id]!.toDouble(), o = order[id]!;
        out[id] = down ? Offset(o * 1.5, r) : Offset(r * 1.5, o);
      }
  }
  return out;
}

/// Places labels so they cover neither things, nor lines, nor each other.
class Placer {
  Placer(this.bounds);
  final Rect bounds;
  final _blocks = <Rect>[];
  final _labels = <Rect>[];
  final _fills = <List<Offset>>[];

  /// Records a filled area (a closed, filled line of a plot). Labels may sit
  /// on it, but then need their full ink to stay readable.
  void fill(List<Offset> polygon) {
    if (polygon.length >= 3) _fills.add(polygon);
  }

  /// Whether a label at [r] sits on a filled area.
  bool overFill(Rect r) {
    final probes = [
      r.center,
      r.topLeft,
      r.topRight,
      r.bottomLeft,
      r.bottomRight,
      r.centerLeft,
      r.centerRight,
    ];
    return _fills.any((f) => probes.any((q) => _inside(f, q)));
  }

  static bool _inside(List<Offset> poly, Offset q) {
    var inside = false;
    for (var i = 0, j = poly.length - 1; i < poly.length; j = i++) {
      final a = poly[i], b = poly[j];
      if ((a.dy > q.dy) != (b.dy > q.dy) &&
          q.dx < (b.dx - a.dx) * (q.dy - a.dy) / (b.dy - a.dy) + a.dx) {
        inside = !inside;
      }
    }
    return inside;
  }

  void block(Rect r) => _blocks.add(r);

  /// Blocks [r] and returns its block, so a label on that thing can ignore
  /// it.
  (int, int) blockOwn(Rect r) {
    _blocks.add(r);
    return (_blocks.length - 1, _blocks.length);
  }

  /// Blocks the ellipse in [r] as thin bands, so labels may use its corners.
  void blockRound(Rect r) {
    const n = 8;
    final h = r.height / n;
    for (var i = 0; i < n; i++) {
      // The band's widest point: its edge nearest the middle.
      final y = ((i + .5) / n - .5).abs() * 2 - 1 / n;
      final half = r.width / 2 * math.sqrt(math.max(0, 1 - y * y));
      _blocks.add(
        Rect.fromLTRB(
          r.center.dx - half,
          r.top + i * h,
          r.center.dx + half,
          r.top + (i + 1) * h,
        ),
      );
    }
  }

  /// Blocks a line through [pts], [w] wide. Returns the blocks it added, so
  /// a label sitting on that line can ignore them.
  (int, int) blockPath(List<Offset> pts, {double w = 8}) {
    final first = _blocks.length;
    for (var i = 0; i + 1 < pts.length; i++) {
      final a = pts[i], b = pts[i + 1];
      final n = math.max(1, ((b - a).distance / 7).ceil());
      for (var k = 0; k <= n; k++) {
        final q = Offset.lerp(a, b, k / n)!;
        _blocks.add(Rect.fromCenter(center: q, width: w, height: w));
      }
    }
    return (first, _blocks.length);
  }

  double _overlap(Rect a, Rect b) {
    final i = a.intersect(b);
    return i.width > 0 && i.height > 0 ? i.width * i.height : 0;
  }

  (double, double, double) _parts(Rect r, (int, int)? ignore) {
    var blocks = 0.0, labels = 0.0;
    for (final (i, b) in _blocks.indexed) {
      if (ignore != null && i >= ignore.$1 && i < ignore.$2) continue;
      blocks += _overlap(r, b);
    }
    for (final b in _labels) {
      labels += _overlap(r, b);
    }
    final outside = r.width * r.height - _overlap(r, bounds);
    return (blocks, labels, outside);
  }

  /// Puts a label of [size] at the best of [candidates] (a point and which
  /// point of the label sits on it). Returns its rectangle and whether it
  /// is clear: inside the part, off every other label, and touching things
  /// or lines with less than a tenth of its area.
  /// Blocks in [ignore] (from [blockPath]) do not count.
  (Rect, bool) place(
    Size size,
    List<(Offset, Alignment)> candidates, {
    (int, int)? ignore,
  }) {
    Rect? best;
    var bestScore = double.infinity;
    var bestClear = false;
    final area = size.width * size.height;
    for (final (i, (pt, a)) in candidates.indexed) {
      final r = Rect.fromLTWH(
        pt.dx - (a.x + 1) / 2 * size.width,
        pt.dy - (a.y + 1) / 2 * size.height,
        size.width,
        size.height,
      );
      final (blocks, labels, outside) = _parts(r, ignore);
      final s = blocks + 3 * labels + 6 * outside + i * .01;
      if (s < bestScore) {
        bestScore = s;
        best = r;
        bestClear = labels < 1 && outside < 1 && blocks < area * .1;
      }
      if (s < 1) break;
    }
    _labels.add(best!);
    return (best, bestClear);
  }

  /// Gives up the spot of a label placed earlier.
  void unblock(Rect r) => _labels.remove(r);

  /// The clear spot for a label of [size] nearest to [from], searched over
  /// the whole part up to [reach] away, for a label that found no room
  /// beside its thing and will hang on a leader line. Claims the spot, or
  /// returns null when there is none.
  Rect? nearestClear(Size size, Offset from, {double reach = 360}) {
    const step = 12.0;
    final area = size.width * size.height;
    final spots = <(double, Rect)>[];
    for (var y = bounds.top; y + size.height <= bounds.bottom; y += step) {
      for (var x = bounds.left; x + size.width <= bounds.right; x += step) {
        final r = Rect.fromLTWH(x, y, size.width, size.height);
        final d = (r.center - from).distance;
        // Too close would sit on the thing itself; that was tried first.
        if (d <= reach) spots.add((d, r));
      }
    }
    spots.sort((a, b) => a.$1.compareTo(b.$1));
    for (final (_, r) in spots) {
      final (blocks, labels, outside) = _parts(r, null);
      if (labels < 1 && outside < 1 && blocks < area * .02) {
        _labels.add(r);
        return r;
      }
    }
    return null;
  }

  /// Candidates around a box: below, above, right, left, then the corners,
  /// then the same further out.
  static List<(Offset, Alignment)> around(
    Rect r, {
    double gap = 6,
    List<double>? gaps,
  }) => [
    for (final d in gaps ?? [gap, gap + 22, gap + 48]) ...[
      (r.bottomCenter + Offset(0, d), Alignment.topCenter),
      (r.topCenter - Offset(0, d), Alignment.bottomCenter),
      (r.centerRight + Offset(d, 0), Alignment.centerLeft),
      (r.centerLeft - Offset(d, 0), Alignment.centerRight),
      (r.bottomRight + Offset(d * .7, d * .7), Alignment.topLeft),
      (r.bottomLeft + Offset(-d * .7, d * .7), Alignment.topRight),
      (r.topRight + Offset(d * .7, -d * .7), Alignment.bottomLeft),
      (r.topLeft + Offset(-d * .7, -d * .7), Alignment.bottomRight),
    ],
  ];
}

/// Resolves [scene] for [ctx]. With [labels] false, only geometry and
/// handles are worked out (used to follow drags).
Resolved resolveScene(ResolveContext ctx, m.Scene scene, {bool labels = true}) {
  final b = _Builder(ctx, labels);
  b.scene(scene);
  return Resolved(b.marks, b.texts, b.handles, b.issues);
}

class _Builder {
  _Builder(this.ctx, this.labels);
  final ResolveContext ctx;
  final bool labels;
  final marks = <Mark>[];
  final texts = <TextMark>[];
  final handles = <Handle>[];
  final issues = <String>[];

  StageLayout get layout => ctx.layout;

  void text(
    String id,
    String t,
    Offset at, {
    Alignment anchor = Alignment.center,
    TextRole role = TextRole.label,
    String tone = '',
    bool onObject = false,
    bool onFill = false,
    double? maxWidth,
    int maxLines = 1,
    double scale = 1,
  }) {
    if (!labels || t.isEmpty) return;
    texts.add(
      TextMark(
        id,
        t,
        x: at.dx,
        y: at.dy,
        anchor: anchor,
        role: role,
        tone: tone,
        onObject: onObject,
        onFill: onFill,
        maxWidth: maxWidth,
        maxLines: maxLines,
        scale: scale,
      ),
    );
  }

  /// Places a label with [placer], trying in turn: the [candidates] beside
  /// its thing; further out with a thin leader line back to the thing at
  /// [from]; on its line [on] on a chip; on a chip on the thing itself
  /// ([onThing], its rect and its own block); the nearest free spot
  /// anywhere in the part on a leader line; and all of that again in
  /// smaller type.
  /// Records a problem only when none of these is clear.
  void placed(
    Placer placer,
    String id,
    String t,
    List<(Offset, Alignment)> candidates, {
    TextRole role = TextRole.label,
    String tone = '',
    String what = '',
    Offset? from,
    List<Offset> on = const [],
    (int, int)? line,
    (Rect, (int, int))? onThing,
  }) {
    if (t.isEmpty) return;
    for (final scale in const [1.0, .85]) {
      final last = scale != 1.0;
      final size = measureText(t, role) * scale + const Offset(6, 4);
      final r = _placeLabel(
        placer,
        id,
        size,
        candidates,
        tone: tone,
        from: from,
        on: on,
        line: line,
        onThing: onThing,
      );
      if (r != null) {
        text(
          id,
          t,
          r.center,
          role: role,
          tone: tone,
          scale: scale,
          onFill: placer.overFill(r),
        );
        return;
      }
      if (last) {
        // Nowhere clear: shown at its best spot, and reported.
        final (best, _) = placer.place(size, candidates);
        issues.add(
          'The label "$t"${what.isEmpty ? '' : ' of $what'} has no free spot and '
          'covers other things or lines. Give the scene more room: fewer things, '
          'shorter labels or things further apart.',
        );
        text(
          id,
          t,
          best.center,
          role: role,
          tone: tone,
          scale: scale,
          onFill: placer.overFill(best),
        );
      }
    }
  }

  /// One round of [placed] for a label of [size]: its clear spot, with any
  /// leader or chip it needs drawn, or null when it found none.
  Rect? _placeLabel(
    Placer placer,
    String id,
    Size size,
    List<(Offset, Alignment)> candidates, {
    String tone = '',
    Offset? from,
    List<Offset> on = const [],
    (int, int)? line,
    (Rect, (int, int))? onThing,
  }) {
    final (r, clear) = placer.place(size, candidates);
    if (clear) return r;
    placer.unblock(r);
    if (from != null) {
      final far = Placer.around(
        Rect.fromCircle(center: from, radius: 12),
        gaps: const [60, 90, 130],
      );
      final (fr, fclear) = placer.place(size, far);
      if (fclear) {
        _leader(placer, id, from, fr, 14);
        return fr;
      }
      placer.unblock(fr);
    }
    // A label of a line with no room beside it sits on the line, on a chip.
    if (on.isNotEmpty) {
      final (cr, cclear) = placer.place(size + const Offset(10, 4), [
        for (final q in on) (q, Alignment.center),
      ], ignore: line);
      if (cclear) {
        marks.add(
          Mark('$id#chip', MarkKind.chip, [
            cr.left,
            cr.top,
            cr.right,
            cr.bottom,
          ], tone: tone.isEmpty ? 'muted' : tone),
        );
        return cr;
      }
      placer.unblock(cr);
    }
    // A large illustration carries its own name on a chip, as a caption on
    // a plate does.
    if (onThing case (final tr, final own)) {
      final (cr, cclear) = placer.place(size + const Offset(10, 4), [
        (tr.bottomCenter - const Offset(0, 10), Alignment.bottomCenter),
        (tr.topCenter + const Offset(0, 10), Alignment.topCenter),
        (tr.center, Alignment.center),
      ], ignore: own);
      if (cclear) {
        marks.add(
          Mark('$id#chip', MarkKind.chip, [
            cr.left,
            cr.top,
            cr.right,
            cr.bottom,
          ], tone: tone.isEmpty ? 'muted' : tone),
        );
        return cr;
      }
      placer.unblock(cr);
    }
    final anchor = from ?? (on.isNotEmpty ? on.first : null);
    if (anchor != null) {
      final nr = placer.nearestClear(size, anchor);
      if (nr != null) {
        _leader(placer, id, anchor, nr, from != null ? 14 : 4);
        return nr;
      }
    }
    return null;
  }

  /// A thin leader line from [from] (starting [gap] out) to the nearest
  /// point of the label at [r].
  void _leader(Placer placer, String id, Offset from, Rect r, double gap) {
    final end = Offset(
      from.dx.clamp(r.left, r.right),
      from.dy.clamp(r.top, r.bottom),
    );
    final len = (end - from).distance;
    if (len <= gap + 2) return;
    final start = from + (end - from) / len * gap;
    placer.blockPath([start, end], w: 6);
    marks.add(
      Mark('$id#leader', MarkKind.seg, [
        start.dx,
        start.dy,
        end.dx,
        end.dy,
      ], extra: 'leader'),
    );
  }

  void scene(m.Scene s) {
    final compact = layout.compact;
    final left = layout.left, right = layout.right;
    var top = compact ? 18.0 : 26.0;
    if (!compact) {
      final capW = math.min(right - left, 900.0);
      final size = measureText(
        s.caption,
        TextRole.caption,
        maxWidth: capW,
        maxLines: 3,
      );
      text(
        'caption',
        s.caption,
        Offset(left, top),
        anchor: Alignment.topLeft,
        role: TextRole.caption,
        maxWidth: capW,
        maxLines: 3,
      );
      top += math.max(size.height, 29) + 26;
    }
    final bottom = layout.contentBottom - (compact ? 16 : 18);
    var areaRight = right;

    // The side panel: live values and sliders for inputs nothing in the
    // scene is bound to.
    final grabbed = _grabbedInputs(s);
    final sliders = [
      for (final i in ctx.visual.inputs)
        if (!grabbed.contains(i.id)) i,
    ];
    if (!compact && (s.values.isNotEmpty || sliders.isNotEmpty)) {
      const panelW = 244.0;
      final px = right - panelW;
      var y = top + 16;
      // Rows follow the type: a label line, then its value.
      final noteH = measureText('Ag', TextRole.note).height;
      final valueH = measureText('Ag', TextRole.value).height;
      final items = <void Function()>[];
      for (final (i, v) in s.values.indexed) {
        final yy = y;
        final shown = formatValue(v.value, v.unit);
        // Long text reads better smaller than squeezed into the big type.
        final big = measureText(shown, TextRole.big).width <= panelW - 40;
        final h = big
            ? measureText(shown, TextRole.big).height
            : measureText(
                shown,
                TextRole.value,
                maxWidth: panelW - 40,
                maxLines: 2,
              ).height;
        // Big digits rise above their line box, so they keep further from
        // the label over them.
        final under = noteH + (big ? 10 : 6);
        items.add(() {
          text(
            'value-label-$i',
            v.label,
            Offset(px + 20, yy),
            anchor: Alignment.topLeft,
            role: TextRole.note,
          );
          text(
            'value-$i',
            shown,
            Offset(px + 20, yy + under),
            anchor: Alignment.topLeft,
            role: big ? TextRole.big : TextRole.value,
            tone: v.tone == 'main' ? 'main' : v.tone,
            maxWidth: big ? null : panelW - 40,
            maxLines: big ? 1 : 2,
          );
        });
        y += under + h + 18;
      }
      for (final input in sliders) {
        final yy = y;
        final value = ctx.values[input.id] ?? input.value;
        // A long label puts the value on its own line; the widest value the
        // slider can show decides, so the row does not jump while dragging.
        final widest = [input.min, input.max, input.value]
            .map(
              (x) =>
                  measureText(formatValue(x, input.unit), TextRole.value).width,
            )
            .reduce(math.max);
        final stacked =
            measureText(input.label, TextRole.note).width + widest + 12 >
            panelW - 40;
        final drop = stacked ? valueH + 4 : 0.0;
        final trackY = math.max(noteH, valueH) + 18 + drop;
        items.add(() {
          text(
            'slider-label-${input.id}',
            input.label,
            Offset(px + 20, yy),
            anchor: Alignment.topLeft,
            role: TextRole.note,
          );
          text(
            'slider-value-${input.id}',
            formatValue(value, input.unit),
            stacked
                ? Offset(px + 20, yy + noteH + 4)
                : Offset(right - 20, yy - 2),
            anchor: stacked ? Alignment.topLeft : Alignment.topRight,
            role: TextRole.value,
          );
          final a = Offset(px + 30, yy + trackY),
              z = Offset(right - 30, yy + trackY);
          final f = (value - input.min) / (input.max - input.min);
          final knob = Offset.lerp(a, z, f.clamp(0, 1))!;
          marks.add(
            Mark('slider-${input.id}', MarkKind.track, [
              a.dx,
              a.dy,
              z.dx,
              knob.dx,
            ]),
          );
          handles.add(
            Handle('slider-${input.id}', input.id, knob, 14, lineTo: (a, z)),
          );
        });
        y += trackY + 36;
      }
      marks.add(Mark('panel', MarkKind.panel, [px, top, right, y]));
      for (final f in items) {
        f();
      }
      areaRight = px - 30;
    }

    final area = Rect.fromLTRB(left, top, areaRight, bottom);
    final parts = s.parts;
    final timelines = [
      for (final p in parts)
        if (p is m.Timeline) p,
    ];
    final others = [
      for (final p in parts)
        if (p is! m.Timeline) p,
    ];
    var main = area;
    if (timelines.isNotEmpty && others.isNotEmpty) {
      // Room for event labels above the line and year ticks below it, at
      // the board's type size, even on a short stage.
      final h = math.min(
        math.max(area.height * .36, 116.0),
        math.min(170.0, area.height * .5),
      );
      main = Rect.fromLTRB(
        area.left,
        area.top,
        area.right,
        area.bottom - h - 16,
      );
      final strip = Rect.fromLTRB(
        area.left,
        area.bottom - h,
        area.right,
        area.bottom,
      );
      _part(timelines.first, strip, parts.indexOf(timelines.first));
    } else if (timelines.isNotEmpty) {
      _part(timelines.first, area, parts.indexOf(timelines.first));
    }
    if (others.isNotEmpty) {
      final weights = [for (final p in others) p is m.Bars ? .8 : 1.0];
      final total = weights.reduce((a, b) => a + b);
      const gap = 44.0;
      final w = main.width - gap * (others.length - 1);
      var x = main.left;
      for (final (i, p) in others.indexed) {
        final pw = w * weights[i] / total;
        _part(p, Rect.fromLTWH(x, main.top, pw, main.height), parts.indexOf(p));
        x += pw + gap;
      }
    }
  }

  Set<String> _grabbedInputs(m.Scene s) {
    final out = <String>{};
    for (final p in s.parts) {
      switch (p) {
        case m.Diagram d:
          for (final t in d.things) {
            if (t.grab != null) out.add(t.grab!);
          }
        case m.Chart c:
          for (final d in c.dots) {
            if (d.grab != null) out.add(d.grab!);
          }
          for (final a in c.arrows) {
            if (a.grab != null) out.add(a.grab!);
          }
        case m.Sketch k:
          for (final sh in k.shapes) {
            if (sh.grab != null) out.add(sh.grab!);
          }
        case m.Timeline() || m.Bars():
          break;
      }
    }
    return out;
  }

  void _part(m.Part p, Rect area, int index) {
    switch (p) {
      case m.Diagram d:
        _diagram(d, area, index);
      case m.Chart c:
        _chart(c, area, index);
      case m.Timeline t:
        _timeline(t, area, index);
      case m.Bars b:
        _bars(b, area, index);
      case m.Sketch s:
        _sketch(s, area, index);
    }
  }

  // Diagram -----------------------------------------------------------------

  /// How far things in a roomy diagram may grow past their normal size.
  static const _growMax = 2.6;

  void _diagram(m.Diagram d, Rect area, int index) {
    final pos = diagramPositions(d);
    final ext = ctx.extents[index] ?? diagramExtent(d);
    final hasBlobs = d.things.any((t) => t is m.Blob);
    // Things keep their size in units; on a short stage they shrink a little
    // so the diagram keeps room for labels.
    final shrink = (area.height / 420).clamp(.72, 1.0);
    final padX = hasBlobs ? 40.0 : 90.0 * shrink;
    final padY = hasBlobs ? 30.0 : 62.0 * shrink;
    final availW = math.max(10.0, area.width - padX * 2);
    final availH = math.max(10.0, area.height - padY * 2);
    // Positions are abstract, so x and y may scale differently: a wide stage
    // spreads a diagram out instead of squeezing it. Blobs are shapes, so
    // they stretch less.
    var sx = ext.width > 1e-6 ? availW / ext.width : double.infinity;
    var sy = ext.height > 1e-6 ? availH / ext.height : double.infinity;
    final maxRatio = hasBlobs ? 1.25 : 2.4;
    if (sx.isFinite && sy.isFinite) {
      sx = math.min(sx, sy * maxRatio);
      sy = math.min(sy, sx * maxRatio);
    }
    if (!sx.isFinite) sx = sy.isFinite ? sy : 1;
    if (!sy.isFinite) sy = sx;
    if (!hasBlobs) {
      sx = math.min(sx, 300);
      sy = math.min(sy, 260);
    }
    final s = math.min(sx, sy);
    final inner = area;
    Offset map(Offset q) =>
        inner.center +
        Offset((q.dx - ext.center.dx) * sx, (q.dy - ext.center.dy) * sy);

    final firstHandle = handles.length;
    // Things: sizes first, so overlapping things can be pushed apart before
    // anything is drawn.
    final rects = <String, Rect>{};
    final shapes = <String, String>{};
    final placer = Placer(area.inflate(6));
    final ordered = [
      ...d.things.whereType<m.Blob>(),
      ...d.things.where((t) => t is! m.Blob),
    ];
    // Nodes packed closer than their normal size (a grid of cells) get the
    // small type and less padding.
    final nodes = d.things.whereType<m.Node>().toList();
    var gapX = double.infinity, gapY = double.infinity, widest = 0.0;
    for (final n in nodes) {
      widest = math.max(
        widest,
        measureText(n.label, TextRole.value).width + 30,
      );
    }
    for (var i = 0; i < nodes.length; i++) {
      for (var j = i + 1; j < nodes.length; j++) {
        final a = map(pos[nodes[i].id]!), c2 = map(pos[nodes[j].id]!);
        final dx = (a.dx - c2.dx).abs(), dy = (a.dy - c2.dy).abs();
        if (dy < 2 && dx > 2) gapX = math.min(gapX, dx);
        if (dx < 2 && dy > 2) gapY = math.min(gapY, dy);
      }
    }
    final dense = gapX < math.max(widest, 56) + 10 || gapY < 54;
    final nodeRole = dense ? TextRole.note : TextRole.value;
    for (final t in ordered) {
      final c = map(pos[t.id]!);
      switch (t) {
        case m.Node n:
          final ts = measureText(n.label, nodeRole);
          final ss = n.sub.isEmpty
              ? Size.zero
              : measureText(n.sub, TextRole.note);
          var w = math.max(ts.width, ss.width) + (dense ? 14 : 30);
          var h = dense
              ? (n.sub.isEmpty ? 28.0 : 42.0)
              : (n.sub.isEmpty ? 44.0 : 60.0);
          // A packed grid keeps its cells apart by the push apart margin
          // below, so it stays a regular grid instead of being shoved about.
          final roomX = gapX - 10, roomY = gapY - 10;
          if (dense) {
            // A sub may shrink to 70% to fit; the box keeps room for that.
            w = math.min(
              w,
              math.max(roomX, math.max(ts.width, ss.width * .7) + 6),
            );
            h = math.min(h, math.max(roomY, 22));
          }
          // A label over a sub needs room for both lines.
          if (n.sub.isNotEmpty) h = math.max(h, ts.height + ss.height + 8);
          if (n.shape == 'round') {
            w = h = dense
                ? math.max(
                    math.min(math.max(w, h), math.min(roomX, roomY)),
                    ts.width + 6,
                  )
                : math.max(math.max(w - 8, h), 58);
          } else {
            w = math.max(w, dense ? 30 : 56);
          }
          rects[t.id] = Rect.fromCenter(center: c, width: w, height: h);
          shapes[t.id] = n.shape == 'round' ? 'round' : 'box';
        case m.Prop pr:
          final size = propSize(pr.kind, 78 * pr.size * shrink);
          rects[t.id] = Rect.fromCenter(
            center: c,
            width: size.width,
            height: size.height,
          );
          shapes[t.id] = 'box';
        case m.Subject sj:
          final art = ctx.library.art(sj.name);
          final side = 92 * subjectSize(d, sj) * shrink;
          final box = art?.box ?? const Size(1, 1);
          final k = side / math.max(box.width, box.height);
          rects[t.id] = Rect.fromCenter(
            center: c,
            width: box.width * k,
            height: box.height * k,
          );
          shapes[t.id] = 'box';
        case m.Atom a:
          rects[t.id] = Rect.fromCircle(
            center: c,
            radius: atomRadius(a.element),
          );
          shapes[t.id] = 'round';
        case m.Blob bl:
          final w = math.max(60.0, bl.w * math.min(sx, s * 1.25)),
              h = math.max(46.0, bl.h * math.min(sy, s * 1.25));
          rects[t.id] = Rect.fromCenter(center: c, width: w, height: h);
          shapes[t.id] = 'blob';
      }
    }

    // Big things (a hero subject) can be larger than the margin around
    // their place: keep each inside the part, shrinking only what is larger
    // than the part itself.
    for (final t in d.things) {
      if (t is m.Blob) continue;
      var r = rects[t.id]!;
      final k = math.min(
        1.0,
        math.min(area.width * .96 / r.width, area.height * .96 / r.height),
      );
      if (k < 1) {
        r = Rect.fromCenter(
          center: r.center,
          width: r.width * k,
          height: r.height * k,
        );
      }
      rects[t.id] = _keepIn(r, area);
    }

    // Things grow to use the room they have: the scene should fill the stage
    // rather than sit small in the middle. The factor is the largest at
    // which no two things come closer than room for a link and its label,
    // and every thing stays inside the part.
    var grow = 1.0;
    if (!dense) {
      const edge = 18.0;
      var k = _growMax;
      final sizedIds = [
        for (final t in d.things)
          if (t is! m.Blob) t.id,
      ];
      final sized = [for (final id in sizedIds) rects[id]!];
      // The gap a pair keeps: room for a link label between labelled links,
      // for the line between plain links, a little for bonds and for things
      // not joined at all.
      final gap = <String, double>{};
      for (final l in d.links) {
        final g =
            l.style == 'bond' || l.style == 'double' || l.style == 'triple'
            ? 26.0
            : l.label.isEmpty
            ? 44.0
            : 64.0;
        for (final key in ['${l.from}|${l.to}', '${l.to}|${l.from}']) {
          gap[key] = math.max(gap[key] ?? 0, g);
        }
      }
      for (var i = 0; i < sized.length; i++) {
        final a = sized[i];
        k = math.min(
          k,
          math.min(
            (math.min(a.center.dx - area.left, area.right - a.center.dx) -
                    edge) /
                (a.width / 2),
            (math.min(a.center.dy - area.top, area.bottom - a.center.dy) -
                    edge) /
                (a.height / 2),
          ),
        );
        for (var j = i + 1; j < sized.length; j++) {
          final b = sized[j];
          final dx = (a.center.dx - b.center.dx).abs();
          final dy = (a.center.dy - b.center.dy).abs();
          final room = gap['${sizedIds[i]}|${sizedIds[j]}'] ?? 32.0;
          // Apart along whichever axis separates them more easily.
          final kx = (dx - room) / ((a.width + b.width) / 2);
          final ky = (dy - room) / ((a.height + b.height) / 2);
          k = math.min(k, math.max(kx, ky));
        }
      }
      grow = k.clamp(1.0, _growMax);
      if (grow > 1) {
        for (final t in d.things) {
          if (t is m.Blob) continue;
          final r = rects[t.id]!;
          rects[t.id] = Rect.fromCenter(
            center: r.center,
            width: r.width * grow,
            height: r.height * grow,
          );
        }
      }
    }

    // Type grows less than shapes: big shapes read as a scene, oversized
    // type reads as shouting.
    final textGrow = math.min(grow, 1.6);

    // Things that would sit on each other are pushed apart, a little at a
    // time and the least overlapping way, and kept inside the part.
    final solid = [
      for (final t in d.things)
        if (t is! m.Blob) t.id,
    ];
    // Linked things keep room between them for the link to show, and for
    // its label when it has one.
    final linked = <String, double>{
      for (final l in d.links)
        if (l.style != 'bond' && l.style != 'double' && l.style != 'triple')
          '${l.from}|${l.to}': l.label.isEmpty ? 14 : 22,
    };
    double padOf(String x, String y) => linked['$x|$y'] ?? linked['$y|$x'] ?? 4;
    void pushApart() {
      for (var round = 0; round < 60; round++) {
        var moved = false;
        for (var i = 0; i < solid.length; i++) {
          for (var j = i + 1; j < solid.length; j++) {
            final a = rects[solid[i]]!, bb = rects[solid[j]]!;
            final pad = padOf(solid[i], solid[j]);
            final o = a.inflate(pad).intersect(bb.inflate(pad));
            if (o.width <= 0 || o.height <= 0) continue;
            moved = true;
            var dir = bb.center - a.center;
            if (dir.distance < .01) dir = Offset(1, (i - j).toDouble() * .1);
            final push = o.width < o.height
                ? Offset((dir.dx >= 0 ? 1 : -1) * (o.width / 2 + .5), 0)
                : Offset(0, (dir.dy >= 0 ? 1 : -1) * (o.height / 2 + .5));
            rects[solid[i]] = _keepIn(a.shift(-push), area);
            rects[solid[j]] = _keepIn(bb.shift(push), area);
          }
        }
        if (!moved) break;
      }
    }

    bool sitting() {
      for (var i = 0; i < solid.length; i++) {
        for (var j = i + 1; j < solid.length; j++) {
          final o = rects[solid[i]]!.intersect(rects[solid[j]]!);
          if (o.width > 6 && o.height > 6) return true;
        }
      }
      return false;
    }

    // Pushing is not enough when the part is too full: things shrink a step
    // at a time until nothing sits on anything else. Illustrations (subjects
    // and props) scale down; boxes only down to the room their text needs.
    final fit = <String, double>{};
    pushApart();
    for (var step = 0; step < 6 && sitting(); step++) {
      for (final t in d.things) {
        final r = rects[t.id]!;
        if (t is m.Subject || t is m.Prop) {
          rects[t.id] = Rect.fromCenter(
            center: r.center,
            width: r.width * .88,
            height: r.height * .88,
          );
          fit[t.id] = (fit[t.id] ?? 1) * .88;
        } else if (t is m.Node && shapes[t.id] == 'box') {
          final ts = measureText(t.label, nodeRole) * textGrow;
          final ss = t.sub.isEmpty
              ? Size.zero
              : measureText(t.sub, TextRole.note) * (textGrow * .7);
          rects[t.id] = Rect.fromCenter(
            center: r.center,
            width: math.max(r.width * .88, math.max(ts.width, ss.width) + 8),
            height: math.max(
              r.height * .88,
              ts.height + (t.sub.isEmpty ? 0 : ss.height + 2) + 6,
            ),
          );
        }
      }
      pushApart();
    }

    for (final t in ordered) {
      final r = rects[t.id]!;
      final c = r.center;
      switch (t) {
        case m.Node n:
          marks.add(
            Mark(t.id, n.shape == 'round' ? MarkKind.round : MarkKind.box, [
              c.dx,
              c.dy,
              r.width,
              r.height,
              n.shape == 'pill' ? r.height / 2 : 12,
            ], tone: n.tone),
          );
          if (n.sub.isEmpty) {
            text(
              '${t.id}#label',
              n.label,
              c,
              role: nodeRole,
              onObject: true,
              scale: textGrow,
            );
          } else {
            // The two lines stacked around the centre, from their heights.
            final hl = measureText(n.label, nodeRole).height * textGrow;
            final ss = measureText(n.sub, TextRole.note);
            // A sub wider than its box (a packed grid) shrinks to fit.
            final subScale =
                textGrow *
                math.max(
                  .7,
                  math.min(1.0, (r.width - 6) / (ss.width * textGrow)),
                );
            final hs = ss.height * subScale;
            final gap = (dense ? 1 : 3) * textGrow;
            final top = c.dy - (hl + gap + hs) / 2;
            text(
              '${t.id}#label',
              n.label,
              Offset(c.dx, top + hl / 2),
              role: nodeRole,
              onObject: true,
              scale: textGrow,
            );
            text(
              '${t.id}#sub',
              n.sub,
              Offset(c.dx, top + hl + gap + hs / 2),
              role: TextRole.note,
              onObject: true,
              scale: subScale,
            );
          }
        case m.Prop pr:
          marks.add(
            Mark(
              t.id,
              MarkKind.prop,
              [c.dx, c.dy, 78 * pr.size * shrink * grow * (fit[t.id] ?? 1)],
              tone: pr.tone,
              extra: pr.kind,
            ),
          );
        case m.Subject sj:
          final art = ctx.library.art(sj.name);
          if (art != null) {
            marks.add(
              Mark(
                t.id,
                MarkKind.subject,
                [c.dx, c.dy, r.width, r.height],
                tone: sj.tone,
                extra: sj.name,
                data: (
                  art,
                  SubjectLook(
                    tone: sj.tone,
                    focus: {for (final sp in sj.spots) sp.part: sp.tone},
                    params: {for (final pa in sj.params) pa.name: pa.value},
                  ),
                ),
              ),
            );
          }
        case m.Atom a:
          marks.add(
            Mark(
              t.id,
              MarkKind.atom,
              [c.dx, c.dy, r.width / 2],
              tone: a.tone,
              extra: a.element,
            ),
          );
          text(
            '${t.id}#label',
            a.element,
            c,
            role: TextRole.value,
            onObject: true,
            tone: 'atom:${a.element}',
            scale: textGrow,
          );
        case m.Blob bl:
          marks.add(
            Mark(t.id, MarkKind.blob, [
              c.dx,
              c.dy,
              r.width,
              r.height,
            ], tone: bl.tone),
          );
      }
      if (t.grab != null) {
        handles.add(
          Handle(
            t.id,
            t.grab!,
            c,
            math.max(18, math.min(r.shortestSide / 2, 40)),
          ),
        );
      }
    }
    final own = <String, (int, int)>{};
    for (final t in d.things) {
      if (shapes[t.id] == 'round') {
        placer.blockRound(rects[t.id]!.inflate(4));
      } else if (t is m.Subject || t is m.Prop) {
        own[t.id] = placer.blockOwn(rects[t.id]!.inflate(4));
      } else if (t is! m.Blob) {
        placer.block(rects[t.id]!.inflate(4));
      }
    }

    // Things still sitting on each other: no room to push them apart.
    for (var i = 0; i < solid.length; i++) {
      for (var j = i + 1; j < solid.length; j++) {
        final a = rects[solid[i]]!, b = rects[solid[j]]!;
        final o = a.intersect(b);
        if (o.width > 6 && o.height > 6) {
          issues.add(
            'Things "${solid[i]}" and "${solid[j]}" overlap. Move them further '
            'apart${d.things.every((t) => t.at != null) ? ' (their "at" values are too close)' : ''}.',
          );
        }
      }
    }

    // Links.
    final linkGeo = <String, List<double>>{};
    final linkBlocks = <String, (int, int)>{};
    final pairs = <String, int>{};
    for (final l in d.links) {
      pairs['${l.from}>${l.to}'] = (pairs['${l.from}>${l.to}'] ?? 0) + 1;
    }
    // A link end at a subject's anchor is that point, not the thing's edge.
    for (final l in d.links) {
      for (final end in [l.from, l.to]) {
        if (rects.containsKey(end)) continue;
        final owner = d.things.where((t) => t.id == ownerOf(end)).firstOrNull;
        if (owner is! m.Subject) continue;
        final art = ctx.library.art(owner.name);
        final q = art == null
            ? null
            : subjectPoint(
                art,
                rects[owner.id]!,
                end.substring(owner.id.length + 1),
              );
        if (q == null) continue;
        rects[end] = Rect.fromCircle(center: q, radius: 1);
        shapes[end] = 'round';
      }
    }
    for (final l in d.links) {
      final ra = rects[l.from], rb = rects[l.to];
      if (ra == null || rb == null || l.from == l.to) continue;
      final first = l.bend == 0 && pairs.containsKey('${l.to}>${l.from}')
          ? .22
          : l.bend;
      final bond =
          l.style == 'bond' || l.style == 'double' || l.style == 'triple';
      final gapA = bond ? -4.0 : 5.0;
      final gapB = bond ? -4.0 : (l.style == 'line' ? 5.0 : 7.0);
      final a0 = ra.center, b0 = rb.center;
      final dir = b0 - a0;
      final len = dir.distance;
      if (len < 1) continue;
      final normal = Offset(dir.dy, -dir.dx) / len;
      List<double> geometry(double bend) {
        final ctrl = Offset.lerp(a0, b0, .5)! + normal * (bend * len * .5);
        final a = _clip(ra, shapes[l.from]!, ctrl, gapA);
        final b = _clip(rb, shapes[l.to]!, ctrl, gapB);
        final c =
            Offset.lerp(a, b, .5)! + normal * (bend * (b - a).distance * .5);
        return [a.dx, a.dy, c.dx, c.dy, b.dx, b.dy];
      }

      List<String> through(List<double> g) => [
        for (final t in d.things)
          if (t.id != ownerOf(l.from) && t.id != ownerOf(l.to) && t is! m.Blob)
            if (_runsThrough(g, rects[t.id]!.deflate(6))) t.id,
      ];
      // A link that runs through a thing bends around it: the bend asked
      // for first, then more and more to either side.
      var g = geometry(first);
      var blocked = bond ? const <String>[] : through(g);
      for (final bend in [.3, -.3, .5, -.5, .75, -.75]) {
        if (blocked.isEmpty) break;
        final g2 = geometry(first + bend);
        final b2 = through(g2);
        if (b2.length < blocked.length) (g, blocked) = (g2, b2);
      }
      linkGeo['${l.from}>${l.to}'] = g;
      marks.insert(
        0,
        Mark(
          '${l.from}>${l.to}',
          MarkKind.link,
          g,
          tone: l.tone,
          extra: l.style,
        ),
      );
      if (!bond) {
        linkBlocks['${l.from}>${l.to}'] = placer.blockPath([
          for (var k = 0; k <= 12; k++) linkPoint(g, k / 12),
        ]);
        for (final id in blocked) {
          issues.add(
            'The link from "${l.from}" to "${l.to}" runs through "$id". '
            'Move "$id" off the line between them, or bend the link.',
          );
        }
      }
    }

    // Groups, drawn behind everything else.
    for (final gr in d.groups) {
      Rect? r;
      for (final id in gr.around) {
        final x = rects[id];
        if (x != null) r = r == null ? x : r.expandToInclude(x);
      }
      if (r == null) continue;
      final hasLabel = gr.label.isNotEmpty;
      final f = Rect.fromLTRB(
        r.left - 18,
        r.top - (hasLabel ? 40 : 18),
        r.right + 18,
        r.bottom + 18,
      );
      marks.insert(
        0,
        Mark(gr.id, MarkKind.frame, [
          f.left,
          f.top,
          f.right,
          f.bottom,
        ], tone: gr.tone),
      );
      if (hasLabel) {
        final ts = measureText(gr.label, TextRole.note);
        final lr = Rect.fromLTWH(f.left + 14, f.top + 8, ts.width, ts.height);
        placer.block(lr.inflate(3));
        text(
          '${gr.id}#label',
          gr.label,
          lr.topLeft,
          anchor: Alignment.topLeft,
          role: TextRole.note,
          tone: gr.tone,
        );
      }
    }

    // Tokens.
    for (final k in d.tokens) {
      var g = linkGeo['${k.from}>${k.to}'];
      var at = k.at;
      if (g == null) {
        final back = linkGeo['${k.to}>${k.from}'];
        if (back == null) continue;
        g = [back[4], back[5], back[2], back[3], back[0], back[1]];
      }
      final hasText = k.label.isNotEmpty && at != null;
      final w = hasText
          ? math.max(26.0, measureText(k.label, TextRole.note).width + 16)
          : 18.0;
      marks.add(
        Mark(k.id, MarkKind.token, [
          ...g,
          at ?? -1,
          hasText ? 13 : 10,
          w,
        ], tone: k.tone),
      );
      if (at != null) {
        final q = linkPoint(g, at);
        // Labels placed later keep off the token's pill.
        placer.block(
          Rect.fromCenter(center: q, width: w + 4, height: hasText ? 30 : 24),
        );
        if (hasText) {
          text(
            '${k.id}#label',
            k.label,
            q,
            role: TextRole.note,
            onObject: true,
          );
        }
      }
    }

    if (!labels) return;
    // Labels outside things.
    for (final t in d.things) {
      final r = rects[t.id]!;
      switch (t) {
        case m.Prop pr when pr.label.isNotEmpty:
          placed(
            placer,
            '${t.id}#label',
            pr.label,
            Placer.around(r),
            what: 'prop "${t.id}"',
            from: r.center,
            onThing: (r, own[t.id]!),
          );
        case m.Subject sj:
          final art = ctx.library.art(sj.name);
          for (final sp in sj.spots) {
            if (sp.label.isEmpty || art == null) continue;
            final q = subjectPoint(art, r, sp.part);
            if (q == null) continue;
            _pointer(
              placer,
              '${t.id}#spot#${sp.part}',
              sp.label,
              q,
              r,
              sp.tone,
              own[t.id],
            );
          }
          if (sj.label.isNotEmpty) {
            placed(
              placer,
              '${t.id}#label',
              sj.label,
              Placer.around(r),
              what: 'subject "${t.id}"',
              from: r.center,
              onThing: (r, own[t.id]!),
            );
          }
        case m.Blob bl when bl.label.isNotEmpty:
          final ts = measureText(bl.label, TextRole.label);
          final inside = [
            (Offset(r.center.dx, r.top + 14), Alignment.topCenter),
            (Offset(r.center.dx, r.bottom - 14), Alignment.bottomCenter),
          ];
          placed(placer, '${t.id}#label', bl.label, [
            ...Placer.around(r, gap: 4).take(4),
            if (ts.width < r.width * .7) ...inside,
            ...Placer.around(r).skip(4),
          ], what: 'blob "${t.id}"');
        default:
          break;
      }
    }
    for (final l in d.links) {
      final g = linkGeo['${l.from}>${l.to}'];
      if (g == null || l.label.isEmpty) continue;
      final mid = linkPoint(g, .5);
      final dir = Offset(g[4] - g[0], g[5] - g[1]);
      final n = dir.distance == 0
          ? const Offset(0, -1)
          : Offset(dir.dy, -dir.dx) / dir.distance;
      final up = n.dy <= 0 ? n : -n;
      placed(
        placer,
        '${l.from}>${l.to}#label',
        l.label,
        [
          for (final d0 in [10.0, 24.0]) ...[
            (mid + up * d0, _alignFor(up)),
            (mid - up * d0, _alignFor(-up)),
          ],
          for (final t0 in [.35, .65, .25, .75])
            for (final side in [up, -up])
              (linkPoint(g, t0) + side * 10, _alignFor(side)),
          (mid + up * 42, _alignFor(up)),
          (mid - up * 42, _alignFor(-up)),
        ],
        role: TextRole.note,
        tone: l.tone == 'muted' ? '' : l.tone,
        what: 'the link from "${l.from}" to "${l.to}"',
        on: [
          for (final t0 in [.5, .4, .6, .3, .7]) linkPoint(g, t0),
        ],
        line: linkBlocks['${l.from}>${l.to}'],
      );
    }
    _hints(placer, firstHandle);
  }

  /// Labels the point [q] of a thing in [r]: the label goes outside the
  /// thing, roughly the way the point faces, with a line and a dot back to
  /// the point.
  void _pointer(
    Placer placer,
    String id,
    String t,
    Offset q,
    Rect r,
    String tone,
    (int, int)? own,
  ) {
    Rect? lr;
    var scale = 1.0;
    for (final k in const [1.0, .85]) {
      scale = k;
      lr = _pointerSpot(
        placer,
        id,
        measureText(t, TextRole.label) * k + const Offset(6, 4),
        q,
        r,
        tone,
        own,
      );
      if (lr != null) break;
    }
    if (lr == null) {
      issues.add(
        'The spot label "$t" has no free spot around the subject. Use fewer '
        'or shorter spot labels, or give the subject more room.',
      );
      lr = Rect.fromCenter(center: q, width: 1, height: 1);
    }
    final end = Offset(
      q.dx.clamp(lr.left, lr.right),
      q.dy.clamp(lr.top, lr.bottom),
    );
    placer.blockPath([q + (end - q) * .35, end], w: 4);
    marks.add(
      Mark(
        '$id#leader',
        MarkKind.seg,
        [q.dx, q.dy, end.dx, end.dy],
        tone: tone,
        extra: 'pointer',
      ),
    );
    text(id, t, lr.center, tone: tone == 'accent' ? '' : tone, scale: scale);
  }

  /// A clear spot for the label of [size] of the point [q] of a thing in
  /// [r]: outside the thing the way the point faces, then anywhere around
  /// it, then on a chip on the subject beside its point, then the nearest
  /// free spot in the part. Null when there is none.
  Rect? _pointerSpot(
    Placer placer,
    String id,
    Size size,
    Offset q,
    Rect r,
    String tone,
    (int, int)? own,
  ) {
    var dir = q - r.center;
    if (dir.distance < 1) dir = const Offset(0, -1);
    final u = dir / dir.distance;
    // Directions tried: straight out, then turning either way.
    final cands = <(Offset, Alignment)>[];
    for (final turn in [0.0, .45, -.45, .9, -.9, 1.4, -1.4]) {
      final v = Offset(
        u.dx * math.cos(turn) - u.dy * math.sin(turn),
        u.dx * math.sin(turn) + u.dy * math.cos(turn),
      );
      // How far along v until outside the thing, plus room.
      final tx = v.dx.abs() < 1e-6
          ? 1e9
          : (v.dx > 0 ? r.right - q.dx : q.dx - r.left) / v.dx.abs();
      final ty = v.dy.abs() < 1e-6
          ? 1e9
          : (v.dy > 0 ? r.bottom - q.dy : q.dy - r.top) / v.dy.abs();
      for (final extra in [26.0, 56.0, 96.0]) {
        final e = q + v * (math.max(0, math.min(tx, ty)) + extra);
        cands.add((e, _alignFor(v)));
      }
    }
    cands.addAll(Placer.around(r, gaps: const [8, 30, 60, 100]));
    final (lr, clear) = placer.place(size, cands);
    if (clear) return lr;
    placer.unblock(lr);
    // No room outside: the label sits on the subject itself, on a chip
    // beside its point, as labels on a large illustration do.
    if (own != null) {
      final (cr, cclear) = placer.place(size + const Offset(14, 6), [
        for (final d in [14.0, 30.0, 50.0]) ...[
          (q + Offset(0, -d), Alignment.bottomCenter),
          (q + Offset(0, d), Alignment.topCenter),
          (q + Offset(d, 0), Alignment.centerLeft),
          (q + Offset(-d, 0), Alignment.centerRight),
        ],
      ], ignore: own);
      if (cclear) {
        marks.add(
          Mark('$id#chip', MarkKind.chip, [
            cr.left,
            cr.top,
            cr.right,
            cr.bottom,
          ], tone: tone),
        );
        return cr;
      }
      placer.unblock(cr);
    }
    return placer.nearestClear(size, q, reach: 420);
  }

  /// Places the drag hints of the handles from [from] on with [placer].
  void _hints(Placer placer, int from) {
    if (!labels) return;
    for (var i = from; i < handles.length; i++) {
      final h = handles[i];
      if (h.lineTo != null) continue;
      var label = h.input;
      for (final inp in ctx.visual.inputs) {
        if (inp.id == h.input) label = inp.label.toLowerCase();
      }
      final hint = 'drag to change $label';
      final size = measureText(hint, TextRole.note) + const Offset(8, 4);
      final ring = Rect.fromCircle(center: h.at, radius: h.radius + 6);
      final (r, _) = placer.place(size, Placer.around(ring, gap: 4));
      handles[i] = Handle(
        h.id,
        h.input,
        h.at,
        h.radius,
        hint: hint,
        hintAt: r.center,
      );
    }
  }

  /// Whether the link with geometry [g] passes through [r].
  bool _runsThrough(List<double> g, Rect r) {
    final pts = [for (var k = 0; k <= 12; k++) linkPoint(g, k / 12)];
    return pts.skip(1).take(11).any(r.contains) || _crosses(pts, r);
  }

  /// [r] moved the least needed to lie inside [area].
  Rect _keepIn(Rect r, Rect area) {
    var dx = 0.0, dy = 0.0;
    if (r.left < area.left) dx = area.left - r.left;
    if (r.right > area.right) dx = area.right - r.right;
    if (r.top < area.top) dy = area.top - r.top;
    if (r.bottom > area.bottom) dy = area.bottom - r.bottom;
    return r.shift(Offset(dx, dy));
  }

  Alignment _alignFor(Offset n) {
    if (n.dy.abs() >= n.dx.abs()) {
      return n.dy < 0 ? Alignment.bottomCenter : Alignment.topCenter;
    }
    return n.dx < 0 ? Alignment.centerRight : Alignment.centerLeft;
  }

  bool _crosses(List<Offset> pts, Rect r) {
    for (var i = 0; i + 1 < pts.length; i++) {
      final a = pts[i], b = pts[i + 1];
      for (var k = 1; k < 4; k++) {
        if (r.contains(Offset.lerp(a, b, k / 4)!)) return true;
      }
    }
    return false;
  }

  /// The point where a line from [r]'s centre towards [toward] leaves the
  /// shape, moved [gap] further out.
  Offset _clip(Rect r, String shape, Offset toward, double gap) {
    final c = r.center;
    final d = toward - c;
    if (d.distance < 1e-6) return c;
    final u = d / d.distance;
    double t;
    switch (shape) {
      case 'round':
        t = r.shortestSide / 2;
      case 'blob':
        final a = r.width / 2, b = r.height / 2;
        t = 1 / math.sqrt(u.dx * u.dx / (a * a) + u.dy * u.dy / (b * b));
      default:
        final tx = u.dx.abs() < 1e-6
            ? double.infinity
            : (r.width / 2) / u.dx.abs();
        final ty = u.dy.abs() < 1e-6
            ? double.infinity
            : (r.height / 2) / u.dy.abs();
        t = math.min(tx, ty);
    }
    return c + u * (t + gap);
  }

  // Chart -------------------------------------------------------------------

  void _chart(m.Chart ch, Rect area, int index) {
    final plot = Rect.fromLTRB(
      area.left + 62,
      area.top + 30,
      area.right - 34,
      area.bottom - 50,
    );
    double px(double x) =>
        plot.left + (x - ch.x.min) / (ch.x.max - ch.x.min) * plot.width;
    double py(double y) =>
        plot.bottom - (y - ch.y.min) / (ch.y.max - ch.y.min) * plot.height;
    Offset map(m.P p) => Offset(
      px(p.x.clamp(ch.x.min, ch.x.max)),
      py(p.y.clamp(ch.y.min, ch.y.max)),
    );
    final placer = Placer(area.inflate(4));
    final firstHandle = handles.length;

    final xt = niceTicks(ch.x.min, ch.x.max, plot.width > 500 ? 6 : 4);
    final yt = niceTicks(ch.y.min, ch.y.max, plot.height > 320 ? 5 : 4);
    for (final x in xt) {
      marks.add(
        Mark('grid-x-$x', MarkKind.seg, [
          px(x),
          plot.top,
          px(x),
          plot.bottom,
        ], extra: 'grid'),
      );
      text(
        'tick-x-$x',
        formatValue(x, ''),
        Offset(px(x), plot.bottom + 10),
        anchor: Alignment.topCenter,
        role: TextRole.note,
        tone: 'soft',
      );
    }
    for (final y in yt) {
      marks.add(
        Mark('grid-y-$y', MarkKind.seg, [
          plot.left,
          py(y),
          plot.right,
          py(y),
        ], extra: 'grid'),
      );
      text(
        'tick-y-$y',
        formatValue(y, ''),
        Offset(plot.left - 10, py(y)),
        anchor: Alignment.centerRight,
        role: TextRole.note,
        tone: 'soft',
      );
    }
    final zeroY = ch.y.min <= 0 && ch.y.max >= 0 ? py(0) : plot.bottom;
    marks.add(
      Mark('axis-x', MarkKind.seg, [
        plot.left,
        zeroY,
        plot.right + 8,
        zeroY,
      ], extra: ch.ground ? 'ground' : 'axis'),
    );
    marks.add(
      Mark('axis-y', MarkKind.seg, [
        plot.left,
        plot.bottom,
        plot.left,
        plot.top - 8,
      ], extra: 'axis'),
    );
    final xl = ch.x.unit.isEmpty ? ch.x.label : '${ch.x.label} (${ch.x.unit})';
    final yl = ch.y.unit.isEmpty ? ch.y.label : '${ch.y.label} (${ch.y.unit})';
    text(
      'axis-x-label',
      xl,
      Offset(plot.right, plot.bottom + 30),
      anchor: Alignment.topRight,
      role: TextRole.label,
    );
    text(
      'axis-y-label',
      yl,
      Offset(plot.left - 4, plot.top - 14),
      anchor: Alignment.bottomLeft,
      role: TextRole.label,
    );
    placer
      ..block(
        Rect.fromLTRB(plot.left - 60, plot.bottom, plot.right, area.bottom),
      )
      ..block(
        Rect.fromLTRB(
          area.left,
          plot.top - 34,
          plot.left + measureText(yl, TextRole.label).width,
          plot.top - 8,
        ),
      )
      ..block(Rect.fromLTRB(area.left, plot.top, plot.left, plot.bottom));

    final lineEnds = <(m.Line, List<Offset>, (int, int))>[];
    for (final l in ch.lines) {
      final pts = [
        for (final q in l.points)
          if (q.x.isFinite && q.y.isFinite) map(q),
      ];
      marks.add(
        Mark(
          l.id,
          MarkKind.poly,
          [
            for (final q in pts) ...[q.dx, q.dy],
          ],
          tone: l.tone,
          extra: [if (l.dashed) 'dashed', if (l.fill) 'fill closed'].join(' '),
        ),
      );
      if (l.fill) placer.fill(pts);
      lineEnds.add((l, pts, placer.blockPath(pts, w: 10)));
    }
    for (final a in ch.arrows) {
      final f = map(a.from), t = map(a.to);
      marks.add(
        Mark(a.id, MarkKind.arrow, [f.dx, f.dy, t.dx, t.dy], tone: a.tone),
      );
      placer.blockPath([f, t], w: 12);
      if (a.grab != null) handles.add(Handle(a.id, a.grab!, t, 22));
    }
    for (final d in ch.dots) {
      final c = map(d.at);
      marks.add(Mark(d.id, MarkKind.dot, [c.dx, c.dy, 10], tone: d.tone));
      placer.block(Rect.fromCircle(center: c, radius: 14));
      if (d.grab != null) handles.add(Handle(d.id, d.grab!, c, 22));
    }
    if (!labels) return;
    for (final d in ch.dots) {
      final c = map(d.at);
      placed(
        placer,
        '${d.id}#label',
        d.label,
        Placer.around(Rect.fromCircle(center: c, radius: 12)),
        tone: d.tone == 'accent' ? 'accent' : d.tone,
        what: 'dot "${d.id}"',
        from: c,
      );
    }
    for (final a in ch.arrows) {
      final t = map(a.to);
      placed(
        placer,
        '${a.id}#label',
        a.label,
        Placer.around(Rect.fromCircle(center: t, radius: 12)),
        tone: a.tone,
        what: 'arrow "${a.id}"',
        from: t,
      );
    }
    for (final (l, pts, blocks) in lineEnds) {
      if (l.label.isEmpty || pts.isEmpty) continue;
      final cands = <(Offset, Alignment)>[];
      for (final d in [10.0, 26.0]) {
        for (final f in [1.0, .9, .8, .65, .5, .35, .2, .1]) {
          final q = pts[((pts.length - 1) * f).round()];
          cands.addAll([
            (q + Offset(0, -d), Alignment.bottomCenter),
            (q + Offset(d, -d), Alignment.bottomLeft),
            (q + Offset(-d, -d), Alignment.bottomRight),
            (q + Offset(0, d), Alignment.topCenter),
            (q + Offset(d, d), Alignment.topLeft),
            (q + Offset(d, 0), Alignment.centerLeft),
          ]);
        }
      }
      placed(
        placer,
        '${l.id}#label',
        l.label,
        cands,
        tone: l.tone,
        what: 'line "${l.id}"',
        on: [
          for (final f in [.85, .7, .5, .3, .15])
            pts[((pts.length - 1) * f).round()],
        ],
        line: blocks,
      );
    }
    _hints(placer, firstHandle);
  }

  // Timeline ----------------------------------------------------------------

  void _timeline(m.Timeline tl, Rect area, int index) {
    final x0 = area.left + 24, x1 = area.right - 24;
    final hasSpans = tl.spans.isNotEmpty;
    final y = hasSpans
        ? area.top + area.height * .5
        : area.top + area.height * .6;
    double px(double v) => x0 + (v - tl.from) / (tl.to - tl.from) * (x1 - x0);
    final placer = Placer(area);
    marks.add(Mark('timeline', MarkKind.seg, [x0, y, x1, y], extra: 'axis'));
    for (final v in niceTicks(
      tl.from,
      tl.to,
      ((x1 - x0) / 140).floor().clamp(3, 9),
    )) {
      marks.add(
        Mark('tick-$v', MarkKind.seg, [
          px(v),
          y - 5,
          px(v),
          y + 5,
        ], extra: 'axis'),
      );
      final label = formatValue(v, tl.unit);
      text(
        'tick-$v',
        label,
        Offset(px(v), y + 10),
        anchor: Alignment.topCenter,
        role: TextRole.note,
        tone: 'soft',
      );
      final ts = measureText(label, TextRole.note);
      placer.block(
        Rect.fromCenter(
          center: Offset(px(v), y + 10 + ts.height / 2),
          width: ts.width + 6,
          height: ts.height + 4,
        ),
      );
    }
    placer.blockPath([Offset(x0, y), Offset(x1, y)], w: 10);
    final now = tl.now;
    if (now != null) {
      marks.add(
        Mark('now', MarkKind.seg, [
          px(now),
          y - 46,
          px(now),
          y + 22,
        ], tone: 'accent'),
      );
      placer.blockPath([Offset(px(now), y - 46), Offset(px(now), y + 22)]);
    }
    // Spans in lanes below the line.
    final lanes = <double>[];
    for (final s in tl.spans) {
      var lane = lanes.indexWhere((end) => end < s.from);
      if (lane < 0) {
        lanes.add(s.to);
        lane = lanes.length - 1;
      } else {
        lanes[lane] = s.to;
      }
      final top = y + 34 + lane * 32;
      final r = Rect.fromLTRB(
        px(s.from),
        top,
        math.max(px(s.to), px(s.from) + 8),
        top + 24,
      );
      marks.add(
        Mark(s.id, MarkKind.box, [
          r.center.dx,
          r.center.dy,
          r.width,
          r.height,
          12,
        ], tone: s.tone),
      );
      placer.block(r.inflate(2));
      if (!labels) continue;
      final ts = measureText(s.label, TextRole.note);
      if (ts.width + 16 < r.width) {
        text(
          '${s.id}#label',
          s.label,
          r.center,
          role: TextRole.note,
          onObject: true,
        );
      } else {
        placed(
          placer,
          '${s.id}#label',
          s.label,
          [
            (r.centerRight + const Offset(8, 0), Alignment.centerLeft),
            (r.centerLeft - const Offset(8, 0), Alignment.centerRight),
            (r.bottomCenter + const Offset(0, 4), Alignment.topCenter),
          ],
          role: TextRole.note,
          what: 'span "${s.id}"',
          from: r.center,
        );
      }
    }
    for (final e in tl.events) {
      final c = Offset(px(e.at), y);
      marks.add(Mark(e.id, MarkKind.dot, [c.dx, c.dy, 8], tone: e.tone));
      placer.block(Rect.fromCircle(center: c, radius: 10));
    }
    if (!labels) return;
    final events = [...tl.events]..sort((a, b) => a.at.compareTo(b.at));
    final below = y + (hasSpans ? 34 + lanes.length * 32 + 8 : 26);
    for (final e in events) {
      final c = Offset(px(e.at), y);
      // Above or below the line near its dot, then in smaller type, then
      // the nearest free spot on a longer leader.
      Rect? r;
      var scale = 1.0;
      for (final k in const [1.0, .85]) {
        scale = k;
        final size = measureText(e.label, TextRole.label) * k;
        final cands = <(Offset, Alignment)>[
          for (final h in [30.0, 60.0, 90.0, 120.0, 150.0])
            for (final shift in [0.0, -.4, .4, -.8, .8]) ...[
              (c + Offset(shift * size.width, -h), Alignment.bottomCenter),
              if (below + h - 30 + size.height < area.bottom)
                (
                  Offset(c.dx + shift * size.width, below + h - 30),
                  Alignment.topCenter,
                ),
            ],
        ];
        final (pr, clear) = placer.place(size + const Offset(6, 4), cands);
        if (clear) {
          r = pr;
          break;
        }
        placer.unblock(pr);
        r = placer.nearestClear(size + const Offset(6, 4), c, reach: 260);
        if (r != null) break;
        if (k != 1.0) {
          issues.add(
            'The event label "${e.label}" has no free spot on the timeline. Use fewer events or shorter labels.',
          );
          (r, _) = placer.place(size + const Offset(6, 4), cands);
        }
      }
      r!;
      final above = r.center.dy < y;
      final from = c + Offset(0, above ? -10 : 10);
      final to = Offset(
        r.center.dx.clamp(r.left + 4, r.right - 4),
        above ? r.bottom : r.top,
      );
      if ((to - from).distance > 8) {
        marks.add(
          Mark('${e.id}#leader', MarkKind.seg, [
            from.dx,
            from.dy,
            to.dx,
            to.dy,
          ], extra: 'leader'),
        );
        placer.blockPath([from, to], w: 4);
      }
      text(
        '${e.id}#label',
        e.label,
        r.center,
        tone: e.tone == 'main' ? '' : e.tone,
        scale: scale,
      );
    }
  }

  // Bars --------------------------------------------------------------------

  void _bars(m.Bars b, Rect area, int index) {
    var top = area.top + 26;
    if (b.title.isNotEmpty) {
      text(
        '${index}bars-title',
        b.title,
        area.topLeft,
        anchor: Alignment.topLeft,
        role: TextRole.label,
      );
      top += 26;
    }
    final base = area.bottom - 28;
    final n = math.max(1, b.bars.length);
    final slot = area.width / n;
    final bw = math.min(78.0, slot * .64);
    final top0 =
        b.max ??
        ctx.barMax[index] ??
        (b.bars.isEmpty
            ? 1
            : b.bars.map((x) => x.value).reduce(math.max) * 1.1);
    final maxV = top0 <= 0 ? 1.0 : top0;
    marks.add(
      Mark('$index-bars-base', MarkKind.seg, [
        area.left,
        base,
        area.right,
        base,
      ], extra: 'axis'),
    );
    for (final (i, bar) in b.bars.indexed) {
      final cx = area.left + slot * (i + .5);
      final h = math.max(4.0, (bar.value / maxV).clamp(0, 1) * (base - top));
      marks.add(
        Mark(bar.id, MarkKind.bar, [
          cx - bw / 2,
          base - h,
          cx + bw / 2,
          base,
        ], tone: bar.tone),
      );
      final v = formatValue(bar.value, b.unit);
      if (measureText(v, TextRole.note).width < slot - 4) {
        text(
          '${bar.id}#value',
          v,
          Offset(cx, base - h - 6),
          anchor: Alignment.bottomCenter,
          role: TextRole.note,
        );
      }
      if (bar.label.isNotEmpty) {
        final role = measureText(bar.label, TextRole.label).width < slot - 4
            ? TextRole.label
            : TextRole.note;
        if (measureText(bar.label, role).width < slot + 6) {
          text(
            '${bar.id}#label',
            bar.label,
            Offset(cx, base + 8),
            anchor: Alignment.topCenter,
            role: role,
          );
        } else {
          issues.add(
            'The bar label "${bar.label}" is wider than its bar\'s room; shorten bar labels to a few characters.',
          );
        }
      }
    }
  }

  // Sketch ------------------------------------------------------------------

  void _sketch(m.Sketch sk, Rect area, int index) {
    final k = math.min(area.width / 160, area.height / 100);
    final o = area.center - Offset(80 * k, 50 * k);
    Offset map(m.P p) => o + Offset(p.x * k, p.y * k);
    final placer = Placer(area);
    final firstHandle = handles.length;
    for (final sh in sk.shapes) {
      switch (sh) {
        case m.Circle c:
          final q = map(c.at);
          marks.add(
            Mark(
              sh.id,
              MarkKind.circle,
              [q.dx, q.dy, c.r * k],
              tone: sh.tone,
              extra: c.fill ? 'fill' : '',
            ),
          );
          if (sh.grab != null) {
            handles.add(Handle(sh.id, sh.grab!, q, math.max(18, c.r * k)));
          }
        case m.Rect r:
          final q = map(r.at);
          marks.add(
            Mark(
              sh.id,
              MarkKind.rect,
              [q.dx, q.dy, r.w * k, r.h * k],
              tone: sh.tone,
              extra: r.fill ? 'fill' : '',
            ),
          );
          if (sh.grab != null) {
            handles.add(
              Handle(sh.id, sh.grab!, q + Offset(r.w * k / 2, r.h * k / 2), 22),
            );
          }
        case m.Seg g:
          final a = map(g.from), b = map(g.to);
          marks.add(
            Mark(
              sh.id,
              MarkKind.seg,
              [a.dx, a.dy, b.dx, b.dy],
              tone: sh.tone,
              extra: [if (g.arrow) 'arrow', if (g.dashed) 'dashed'].join(' '),
            ),
          );
          if (sh.grab != null) handles.add(Handle(sh.id, sh.grab!, b, 22));
        case m.Poly p:
          marks.add(
            Mark(
              sh.id,
              MarkKind.poly,
              [
                for (final q in p.points) ...[map(q).dx, map(q).dy],
              ],
              tone: sh.tone,
              extra: [
                if (p.closed) 'closed',
                if (p.fill) 'fill',
                'thin',
              ].join(' '),
            ),
          );
        case m.Label l:
          final role = l.big ? TextRole.big : TextRole.label;
          text(
            sh.id,
            l.text,
            map(l.at),
            role: role,
            tone: sh.tone == 'main' ? '' : sh.tone,
          );
          placer.block(
            Rect.fromCenter(
              center: map(l.at),
              width: measureText(l.text, role).width + 6,
              height: measureText(l.text, role).height + 4,
            ),
          );
      }
    }
    for (final h in handles.skip(firstHandle)) {
      placer.block(Rect.fromCircle(center: h.at, radius: h.radius));
    }
    _hints(placer, firstHandle);
  }
}

/// Round tick values from [min] to [max], about [count] of them.
List<double> niceTicks(double min, double max, int count) {
  final span = max - min;
  if (!(span > 0) || !span.isFinite) return [min];
  final raw = span / math.max(1, count);
  final mag = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
  final norm = raw / mag;
  final step =
      (norm < 1.5
          ? 1
          : norm < 3
          ? 2
          : norm < 7
          ? 5
          : 10) *
      mag;
  final out = <double>[];
  for (var v = (min / step).ceil() * step; v <= max + step * 1e-9; v += step) {
    out.add(double.parse(v.toStringAsFixed(10)));
  }
  return out;
}

/// The palette-aware colour of a text mark.
Color textColor(StagePalette p, TextMark t) {
  if (t.tone.startsWith('atom:')) return atomColors(t.tone.substring(5)).$2;
  if (t.onObject) return objectInk;
  // On a filled area a faint ink loses its contrast; the full ink keeps it.
  if (t.onFill && (t.tone.isEmpty || t.tone == 'muted')) return p.ink;
  if (t.tone.isEmpty) {
    return switch (t.role) {
      TextRole.caption || TextRole.value => p.ink,
      TextRole.big => p.goldInk,
      TextRole.label => p.inkSoft,
      // The faint ink is too close to the night sky's limit for text the
      // tutor does not control the background of.
      TextRole.note => p.isNight ? p.inkSoft : p.inkFaint,
    };
  }
  if (t.tone == 'muted' && p.isNight) return p.inkSoft;
  return toneInk(p, t.tone);
}
