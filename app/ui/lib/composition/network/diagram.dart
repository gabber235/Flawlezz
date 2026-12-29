import 'dart:ui';

import 'package:flutter/foundation.dart';

/// The public result of draw_diagram. The tool can only supply finite
/// geometry and short captions. Invalid drawings use the plain-text reply.
@immutable
class TutorDiagram {
  const TutorDiagram._(this.title, this.description, this.lines, this.labels);
  final String title, description;
  final List<(Offset, Offset)> lines;
  final Map<Offset, String> labels;

  static TutorDiagram? parse(Map value) {
    if (value
        case {
          'title': String title,
          'description': String description,
          'lines': List lines,
          'labels': List labels,
        }
        when title.trim().isNotEmpty &&
            title.length <= 40 &&
            description.trim().isNotEmpty &&
            description.length <= 400 &&
            lines.isNotEmpty &&
            lines.length <= 24 &&
            labels.length <= 8) {
      Offset? point(Object? x, Object? y) =>
          x is num && y is num && x >= 0 && x <= 600 && y >= 0 && y <= 320
          ? Offset(x.toDouble() - 300, y.toDouble() - 160)
          : null;
      final strokes = <(Offset, Offset)>[];
      for (final l in lines) {
        if (l is! Map) return null;
        final a = point(l['x1'], l['y1']), b = point(l['x2'], l['y2']);
        if (a == null || b == null || a == b) return null;
        strokes.add((a, b));
      }
      final captions = <Offset, String>{};
      for (final label in labels) {
        if (label is! Map) return null;
        final at = point(label['x'], label['y']), text = label['text'];
        if (at == null ||
            captions.containsKey(at) ||
            text is! String ||
            text.trim().isEmpty ||
            text.length > 32) {
          return null;
        }
        captions[at] = text.trim();
      }
      return TutorDiagram._(
        title.trim(),
        description.trim(),
        List.unmodifiable(strokes),
        Map.unmodifiable(captions),
      );
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is TutorDiagram &&
      title == other.title &&
      description == other.description &&
      listEquals(lines, other.lines) &&
      mapEquals(labels, other.labels);

  @override
  int get hashCode => Object.hash(
    title,
    description,
    Object.hashAll(lines),
    Object.hashAllUnordered(
      labels.entries.map((e) => Object.hash(e.key, e.value)),
    ),
  );
}
