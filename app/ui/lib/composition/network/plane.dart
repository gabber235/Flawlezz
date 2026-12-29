import 'dart:math' as math;
import 'dart:ui';

/// Maps a point p to `offset + p * scale`.
typedef Placement = ({Offset offset, double scale});

extension PlacementMath on Placement {
  Offset call(Offset p) => offset + p * scale;
  Rect rect(Rect r) => Rect.fromPoints(call(r.topLeft), call(r.bottomRight));

  /// Applies [inner] first, then this placement.
  Placement after(Placement inner) =>
      (offset: call(inner.offset), scale: scale * inner.scale);
}

/// Where every version lies on the pulled back desk. The plane scrolls
/// vertically when the versions need more room than the [viewport] has.
class DeskPlane {
  const DeskPlane._(this.viewport, this.height, this.cells, this.homes);

  /// Lays out versions that occupy [bounds] in their own coordinates. Each
  /// cell keeps [caption] pixels free beneath its drawing.
  factory DeskPlane.arrange(Size viewport, List<Rect> bounds, double caption) {
    final frames = [for (final b in bounds) b.inflate(16)];
    final n = frames.length;
    final wide = viewport.width >= 620 && n > 1;
    DeskPlane? best;
    var bestScale = 0.0;
    for (var columns = wide ? 2 : 1; columns <= (wide ? n : 1); columns++) {
      if (columns > 2 && viewport.width / columns < 300) break;
      final plane = DeskPlane._grid(viewport, frames, caption, columns);
      final scale = plane.homes.fold(0.0, (sum, h) => sum + h.scale);
      if (scale > bestScale * 1.01) {
        best = plane;
        bestScale = scale;
      }
    }
    return best!;
  }

  factory DeskPlane._grid(
    Size viewport,
    List<Rect> frames,
    double caption,
    int columns,
  ) {
    const gap = 16.0, margin = 14.0, inset = 12.0;
    final n = frames.length, rows = (n / columns).ceil();
    final width = (viewport.width - margin * 2 - gap * (columns - 1)) / columns;
    // Beyond two rows, let the next one peek in to show that there is more.
    final share =
        (viewport.height - margin * 2 - gap * (rows - 1)) /
        (rows <= 2 ? rows : 2.3);
    final room = (share - caption - inset).clamp(130.0, 430.0);
    double fit(Rect f, double tall) =>
        math.min(.85, math.min((width - inset * 2) / f.width, tall / f.height));
    // Captions stay close to the drawings instead of filling a tall phone.
    final art = frames
        .map((f) => f.height * fit(f, room))
        .fold(130.0, math.max);
    final tall = inset + art + caption;
    final used = rows * tall + gap * (rows - 1) + margin * 2;
    final height = math.max(viewport.height, used);
    final top = (height - used) / 2 + margin;
    final cells = <Rect>[
      for (var i = 0; i < n; i++)
        () {
          final row = i ~/ columns;
          final inRow = math.min(columns, n - row * columns);
          final left = (viewport.width - inRow * width - gap * (inRow - 1)) / 2;
          return Rect.fromLTWH(
            left + (i % columns) * (width + gap),
            top + row * (tall + gap),
            width,
            tall,
          );
        }(),
    ];
    return DeskPlane._(viewport, height, cells, [
      for (var i = 0; i < n; i++)
        () {
          final scale = fit(frames[i], art);
          final centre = cells[i].topCenter + Offset(0, inset + art / 2);
          return (offset: centre - frames[i].center * scale, scale: scale);
        }(),
    ]);
  }

  final Size viewport;
  final double height;

  /// Tap target of each version, and the placement of its drawing.
  final List<Rect> cells;
  final List<Placement> homes;

  /// The scroll position that brings version [i] closest to the middle.
  double scrollTo(int i) => (cells[i].center.dy - viewport.height / 2).clamp(
    0.0,
    math.max(0.0, height - viewport.height),
  );

  /// The camera that puts version [i] exactly where the [editor] shows it.
  Placement closeUp(int i, Placement editor) {
    final scale = editor.scale / homes[i].scale;
    return (offset: editor.offset - homes[i].offset * scale, scale: scale);
  }
}

/// Moves a camera from [a] to [b]. A constant zoom ratio around one fixed
/// point keeps everything on a single surface throughout the move.
Placement glide(Placement a, Placement b, double t) {
  final scale = a.scale * math.pow(b.scale / a.scale, t);
  // Equal scales have no fixed point: that move is a plain pan.
  final along = (a.scale - b.scale).abs() < .001
      ? t
      : (a.scale - scale) / (a.scale - b.scale);
  return (offset: Offset.lerp(a.offset, b.offset, along)!, scale: scale);
}
