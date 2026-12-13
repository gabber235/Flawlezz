// The shared visual library: illustrated subjects and scene layouts that a
// strong model builds offline, so a fast model only composes them in a
// lesson. An entry is plain JSON, so it can be stored anywhere, searched,
// shipped to the app and rewritten by a curator (add, merge, expand,
// prune) without touching code. See library/README.md in visual_script for
// the file format.

import 'dart:ui';

import 'package:path_parsing/path_parsing.dart';

/// What an entry offers.
enum EntryKind {
  /// One drawn thing with named parts, anchors and parameters, placed with
  /// `Subject(...)`.
  subject,

  /// An arrangement of slots for a kind of scene, used by copying its
  /// usage code.
  layout,
}

/// A library entry. [json] keeps every field, also the ones the app does
/// not read (renders, checks, origin, history), so tools can rewrite an
/// entry without losing what they do not know.
class LibraryEntry {
  LibraryEntry._(
    this.json, {
    required this.id,
    required this.version,
    required this.kind,
    required this.title,
    required this.description,
    required this.tags,
    required this.usage,
    required this.example,
    this.art,
    this.slots = const [],
  });

  /// Reads and checks an entry. Throws a [FormatException] that names the
  /// field at fault.
  factory LibraryEntry.fromJson(Map<String, Object?> json) {
    String str(String k, {bool required = true}) {
      final v = json[k];
      if (v is String && (v.trim().isNotEmpty || !required)) return v;
      if (v == null && !required) return '';
      throw FormatException('"$k" must be a non-empty string');
    }

    final id = str('id');
    if (!RegExp(r'^[a-z0-9]+(-[a-z0-9]+)*$').hasMatch(id)) {
      throw FormatException('"id" "$id" must be lower case words joined by -');
    }
    final version = json['version'];
    if (version is! int || version < 1) {
      throw const FormatException('"version" must be a whole number from 1');
    }
    final kind = switch (json['kind']) {
      'subject' => EntryKind.subject,
      'layout' => EntryKind.layout,
      final k => throw FormatException('"kind" "$k" must be subject or layout'),
    };
    final tags = json['tags'];
    if (tags is! List || tags.isEmpty || tags.any((t) => t is! String)) {
      throw const FormatException('"tags" must be a non-empty list of words');
    }
    return LibraryEntry._(
      json,
      id: id,
      version: version,
      kind: kind,
      title: str('title'),
      description: str('description'),
      tags: tags.cast<String>(),
      usage: str('usage'),
      example: str('example'),
      art: kind == EntryKind.subject
          ? SubjectArt.fromJson(_map(json['art'], 'art'))
          : null,
      slots: kind == EntryKind.layout
          ? [
              for (final (i, s) in _list(json['slots'], 'slots').indexed)
                LayoutSlot.fromJson(_map(s, 'slots[$i]')),
            ]
          : const [],
    );
  }

  final Map<String, Object?> json;
  final String id, title, description, usage, example;
  final int version;
  final EntryKind kind;
  final List<String> tags;

  /// The drawing, for a subject.
  final SubjectArt? art;

  /// The named places of a layout.
  final List<LayoutSlot> slots;
}

/// A named place in a layout, in diagram units.
class LayoutSlot {
  LayoutSlot(this.name, this.about, this.at, this.size);
  factory LayoutSlot.fromJson(Map<String, Object?> j) => LayoutSlot(
    j['name'] as String? ?? (throw const FormatException('slot needs "name"')),
    j['about'] as String? ?? '',
    _offset(j['at'], 'slot at'),
    (j['size'] as num?)?.toDouble() ?? 1,
  );
  final String name, about;
  final Offset at;
  final double size;
}

/// A drawing in its own box, made of filled and stroked SVG paths, with
/// named parts that can be pointed out, anchors that links attach to and
/// parameters that move shapes.
class SubjectArt {
  SubjectArt({
    required this.box,
    required this.palette,
    required this.shapes,
    required this.parts,
    required this.anchors,
    required this.params,
    required this.ground,
  });

  factory SubjectArt.fromJson(Map<String, Object?> j) {
    final box = _offset(j['box'], 'art box');
    if (box.dx <= 0 || box.dy <= 0) {
      throw const FormatException('"art.box" must be a positive [w, h]');
    }
    final palette = <String, (Color, Color)>{};
    for (final e in _map(j['palette'] ?? {}, 'art.palette').entries) {
      final v = e.value;
      if (v is String) {
        final c = _hex(v, 'palette ${e.key}');
        palette[e.key] = (c, c);
      } else if (v is List && v.length == 2) {
        palette[e.key] = (
          _hex(v[0], 'palette ${e.key}'),
          _hex(v[1], 'palette ${e.key}'),
        );
      } else {
        throw FormatException(
          'palette "${e.key}" must be "#rrggbb" or ["#day", "#night"]',
        );
      }
    }
    final parts = <String, ArtPart>{};
    for (final e in _map(j['parts'] ?? {}, 'art.parts').entries) {
      final p = _map(e.value, 'part ${e.key}');
      parts[e.key] = ArtPart(
        p['label'] as String? ?? e.key,
        _offset(p['at'], 'part ${e.key} at'),
      );
    }
    final anchors = <String, Offset>{
      for (final e in _map(j['anchors'] ?? {}, 'art.anchors').entries)
        e.key: _offset(e.value, 'anchor ${e.key}'),
    };
    final params = <String, ArtParam>{};
    for (final e in _map(j['params'] ?? {}, 'art.params').entries) {
      final p = _map(e.value, 'param ${e.key}');
      params[e.key] = ArtParam(
        (p['min'] as num?)?.toDouble() ?? 0,
        (p['max'] as num?)?.toDouble() ?? 1,
        (p['value'] as num?)?.toDouble() ?? 0,
        p['about'] as String? ?? '',
      );
    }
    final shapes = <ArtShape>[];
    final raw = _list(j['shapes'], 'art.shapes');
    if (raw.isEmpty || raw.length > 600) {
      throw const FormatException('"art.shapes" must have 1 to 600 shapes');
    }
    for (final (i, s) in raw.indexed) {
      shapes.add(
        ArtShape.fromJson(_map(s, 'shapes[$i]'), 'shapes[$i]', palette, {
          ...parts.keys,
        }, params),
      );
    }
    // The drawing is fitted by its box, so shapes outside it would spill
    // over other things.
    final room = (Offset.zero & Size(box.dx, box.dy)).inflate(
      .04 * (box.dx > box.dy ? box.dx : box.dy),
    );
    for (final (i, sh) in shapes.indexed) {
      final b = sh.path.getBounds();
      if (sh.blur == 0 && sh.change == null && !room.contains(b.topLeft) ||
          sh.blur == 0 && sh.change == null && !room.contains(b.bottomRight)) {
        throw FormatException(
          'shapes[$i] reaches outside "box" ${box.dx.round()} x '
          '${box.dy.round()} (its bounds are ${b.left.round()}, '
          '${b.top.round()} to ${b.right.round()}, ${b.bottom.round()}); '
          'keep every shape inside the box or make the box bigger',
        );
      }
    }
    return SubjectArt(
      box: Size(box.dx, box.dy),
      palette: palette,
      shapes: shapes,
      parts: parts,
      anchors: anchors,
      params: params,
      ground: j['ground'] == true,
    );
  }

  final Size box;
  final Map<String, (Color, Color)> palette;
  final List<ArtShape> shapes;
  final Map<String, ArtPart> parts;
  final Map<String, Offset> anchors;
  final Map<String, ArtParam> params;

  /// Whether it stands on the ground (gets a contact shadow).
  final bool ground;

  /// Where a part or anchor named [name] is, in the box; null if none.
  Offset? point(String name) => anchors[name] ?? parts[name]?.at;
}

/// A part that can be pointed out: its default label and where a label's
/// leader line ends.
class ArtPart {
  ArtPart(this.label, this.at);
  final String label;
  final Offset at;
}

class ArtParam {
  ArtParam(this.min, this.max, this.value, this.about);
  final double min, max, value;
  final String about;
}

/// A colour by palette name, a stage colour (`@tone`, `@ink`, `@paper`) or
/// `#rrggbb`, with an alpha.
class ColorRef {
  ColorRef(this.name, this.fixed, this.alpha);
  final String name;
  final (Color, Color)? fixed;
  final double alpha;
}

/// A fill or stroke paint: one colour, or a linear or radial gradient in
/// box units.
class ArtPaint {
  ArtPaint.solid(this.color) : stops = const [], linear = null, radial = null;
  ArtPaint.gradient(this.stops, {this.linear, this.radial}) : color = null;
  final ColorRef? color;
  final List<(ColorRef, double)> stops;
  final (Offset, Offset)? linear;
  final (Offset, double)? radial;
}

/// How a shape keeps moving: `pulse` (scale), `sway` (rotate back and
/// forth), `spin`, `bob` (up and down), `flicker` (opacity).
class ArtMotion {
  ArtMotion(this.kind, this.origin, this.amount, this.period);
  final String kind;
  final Offset origin;
  final double amount, period;
}

/// How a parameter moves a shape between its minimum and maximum.
class ArtChange {
  ArtChange(
    this.param, {
    required this.origin,
    this.rotate,
    this.translate,
    this.scale,
    this.opacity,
  });
  final String param;
  final Offset origin;
  final (double, double)? rotate, scale, opacity;
  final (Offset, Offset)? translate;
}

/// One path of a drawing.
class ArtShape {
  ArtShape({
    required this.path,
    this.fill,
    this.stroke,
    this.width = 0,
    this.opacity = 1,
    this.blur = 0,
    this.part,
    this.motion,
    this.change,
  });

  factory ArtShape.fromJson(
    Map<String, Object?> j,
    String where,
    Map<String, (Color, Color)> palette,
    Set<String> parts,
    Map<String, ArtParam> params,
  ) {
    final d = j['d'];
    if (d is! String || d.trim().isEmpty) {
      throw FormatException('$where needs "d", an SVG path');
    }
    final path = Path();
    try {
      writeSvgPathDataToPath(d, _PathProxy(path));
    } catch (e) {
      throw FormatException('$where "d" is not a valid SVG path: $e');
    }
    final part = j['part'] as String?;
    if (part != null && !parts.contains(part)) {
      throw FormatException('$where part "$part" is not in art.parts');
    }
    ArtPaint? paint(String k) {
      final v = j[k];
      if (v == null) return null;
      return _paint(v, '$where $k', palette);
    }

    ArtMotion? motion;
    if (j['motion'] case final Map<String, Object?> m) {
      final kind = m['kind'] as String? ?? '';
      if (!{'pulse', 'sway', 'spin', 'bob', 'flicker'}.contains(kind)) {
        throw FormatException(
          '$where motion kind "$kind" must be pulse, sway, spin, bob or flicker',
        );
      }
      motion = ArtMotion(
        kind,
        m['origin'] == null ? Offset.zero : _offset(m['origin'], where),
        (m['amount'] as num?)?.toDouble() ?? .05,
        ((m['period'] as num?)?.toDouble() ?? 2).clamp(.3, 30),
      );
    }
    ArtChange? change;
    if (j['change'] case final Map<String, Object?> c) {
      final param = c['param'] as String? ?? '';
      if (!params.containsKey(param)) {
        throw FormatException('$where change param "$param" is not in params');
      }
      (double, double)? pair(String k) => switch (c[k]) {
        [final num a, final num b] => (a.toDouble(), b.toDouble()),
        null => null,
        _ => throw FormatException('$where change $k must be [from, to]'),
      };
      change = ArtChange(
        param,
        origin: c['origin'] == null ? Offset.zero : _offset(c['origin'], where),
        rotate: pair('rotate'),
        scale: pair('scale'),
        opacity: pair('opacity'),
        translate: switch (c['translate']) {
          [final a, final b] => (_offset(a, where), _offset(b, where)),
          null => null,
          _ => throw FormatException(
            '$where change translate must be [[x, y], [x, y]]',
          ),
        },
      );
    }
    return ArtShape(
      path: path,
      fill: paint('fill'),
      stroke: paint('stroke'),
      width: (j['width'] as num?)?.toDouble() ?? 2,
      opacity: ((j['opacity'] as num?)?.toDouble() ?? 1).clamp(0, 1),
      blur: ((j['blur'] as num?)?.toDouble() ?? 0).clamp(0, 80),
      part: part,
      motion: motion,
      change: change,
    );
  }

  final Path path;
  final ArtPaint? fill, stroke;
  final double width, opacity, blur;
  final String? part;
  final ArtMotion? motion;
  final ArtChange? change;
}

ArtPaint _paint(Object v, String where, Map<String, (Color, Color)> palette) {
  if (v is String) return ArtPaint.solid(_ref(v, where, palette));
  final m = _map(v, where);
  final raw = _list(m['stops'], '$where stops');
  if (raw.length < 2) throw FormatException('$where needs 2 or more stops');
  final stops = <(ColorRef, double)>[
    for (final (i, s) in raw.indexed)
      switch (s) {
        [final String c, final num t] => (
          _ref(c, where, palette),
          t.toDouble(),
        ),
        final String c => (_ref(c, where, palette), i / (raw.length - 1)),
        _ => throw FormatException(
          '$where stop $i must be "colour" or [colour, t]',
        ),
      },
  ];
  if (m['linear'] case [
    final num x1,
    final num y1,
    final num x2,
    final num y2,
  ]) {
    return ArtPaint.gradient(
      stops,
      linear: (
        Offset(x1.toDouble(), y1.toDouble()),
        Offset(x2.toDouble(), y2.toDouble()),
      ),
    );
  }
  if (m['radial'] case [final num cx, final num cy, final num r]) {
    return ArtPaint.gradient(
      stops,
      radial: (Offset(cx.toDouble(), cy.toDouble()), r.toDouble()),
    );
  }
  throw FormatException(
    '$where must be a colour, {"linear": [x1, y1, x2, y2], "stops": [...]} '
    'or {"radial": [cx, cy, r], "stops": [...]}',
  );
}

ColorRef _ref(String s, String where, Map<String, (Color, Color)> palette) {
  var name = s.trim();
  var alpha = 1.0;
  final slash = name.indexOf('/');
  if (slash > 0) {
    alpha =
        double.tryParse(name.substring(slash + 1)) ??
        (throw FormatException(
          '$where colour "$s": alpha after / must be a number',
        ));
    name = name.substring(0, slash);
  }
  if (name.startsWith('#')) {
    final c = _hex(name, where);
    return ColorRef(name, (c, c), alpha.clamp(0, 1));
  }
  if (const {'@tone', '@ink', '@paper', '@glow'}.contains(name)) {
    return ColorRef(name, null, alpha.clamp(0, 1));
  }
  final p = palette[name];
  if (p == null) {
    throw FormatException('$where colour "$name" is not in art.palette');
  }
  return ColorRef(name, p, alpha.clamp(0, 1));
}

Color _hex(Object? v, String where) {
  if (v is String) {
    final m = RegExp(r'^#([0-9a-fA-F]{6})([0-9a-fA-F]{2})?$').firstMatch(v);
    if (m != null) {
      final rgb = int.parse(m[1]!, radix: 16);
      final a = m[2] == null ? 255 : int.parse(m[2]!, radix: 16);
      return Color((a << 24) | rgb);
    }
  }
  throw FormatException('$where: "$v" must be a colour like #e86a6a');
}

Offset _offset(Object? v, String where) => switch (v) {
  [final num x, final num y] => Offset(x.toDouble(), y.toDouble()),
  _ => throw FormatException('$where must be [x, y]'),
};

Map<String, Object?> _map(Object? v, String where) => v is Map
    ? v.cast<String, Object?>()
    : throw FormatException('"$where" must be an object');

List<Object?> _list(Object? v, String where) => v is List
    ? v.cast<Object?>()
    : throw FormatException('"$where" must be a list');

class _PathProxy extends PathProxy {
  _PathProxy(this.p);
  final Path p;
  @override
  void close() => p.close();
  @override
  void cubicTo(
    double x1,
    double y1,
    double x2,
    double y2,
    double x3,
    double y3,
  ) => p.cubicTo(x1, y1, x2, y2, x3, y3);
  @override
  void lineTo(double x, double y) => p.lineTo(x, y);
  @override
  void moveTo(double x, double y) => p.moveTo(x, y);
}

/// A set of entries by id.
class Library {
  Library(Iterable<LibraryEntry> entries)
    : entries = {for (final e in entries) e.id: e};

  /// No entries: subjects cannot be drawn and the check says so.
  static final empty = Library(const []);

  final Map<String, LibraryEntry> entries;

  LibraryEntry? operator [](String id) => entries[id];

  /// The subject named [id], or null.
  SubjectArt? art(String id) => entries[id]?.art;
}
