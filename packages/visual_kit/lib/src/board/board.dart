import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../grab/grabbable.dart';
import '../stage/settings.dart';
import '../stage/place.dart';
import '../stage/stage.dart';
import '../steps/step_bar.dart';
import '../steps/visual.dart';
import 'marks.dart';
import '../library/entry.dart';
import 'model.dart' as m;
import 'resolve.dart';
import 'validate.dart';

/// Builds the scene for one step. A tutor program's `frame` function, or a
/// plain Dart function for a visual written in the app.
typedef FrameFunction = m.Scene Function(m.Frame frame);

/// A visual described as data: what it declares and how to build each step.
/// The board turns it into everything the kit needs: the step bar's parts,
/// the inputs, and a scene that lays out, labels, animates and draws itself.
///
/// [frame] is called once per step and input values, never per animation
/// frame; results are cached, so a slow interpreted function stays cheap.
class Board {
  Board(this.visual, this.frame, {Library? library})
    : library = library ?? Library.empty;
  final m.Visual visual;
  final FrameFunction frame;

  /// Where the visual's `Subject`s find their drawings.
  final Library library;

  /// How long each step plays, and how much of it the change between steps
  /// takes.
  static const stepSeconds = 3.2, changeSeconds = 1.5;

  late final VisualSpec spec = VisualSpec(
    title: visual.title,
    parts: [
      for (final s in visual.steps)
        StepPart(s, seconds: stepSeconds, replayOnGrab: true),
    ],
    inputs: [
      for (final i in visual.inputs)
        InputSpec(
          i.id,
          min: i.min,
          max: i.max,
          initial: i.value.clamp(i.min, i.max),
          step: i.step,
          label: i.label,
        ),
    ],
  );

  int get stepCount => math.max(1, visual.steps.length);

  Map<String, double> get defaults => {
    for (final i in visual.inputs) i.id: i.value,
  };

  static String _key(Map<String, double> values) => [
    for (final e in values.entries) '${e.key}=${e.value.toStringAsFixed(4)}',
  ].join('&');

  final _scenes = <String, m.Scene>{};
  final _fits = <String, (Map<int, Rect>, Map<int, double>)>{};
  final _resolved = <String, Resolved>{};
  final _paths = <String, GrabRule>{};

  /// The scene of [step] for [values]. Throws what the frame function threw.
  m.Scene sceneAt(int step, Map<String, double> values) {
    final key = '$step|${_key(values)}';
    final hit = _scenes[key];
    if (hit != null) return hit;
    if (_scenes.length > 600) _scenes.clear();
    return _scenes[key] = frame(m.Frame(step, Map.unmodifiable(values)));
  }

  (Map<int, Rect>, Map<int, double>) _fit(Map<String, double> values) =>
      _fits.putIfAbsent(_key(values), () {
        final extents = <int, Rect>{};
        final bars = <int, double>{};
        for (var s = 0; s < stepCount; s++) {
          final scene = sceneAt(s, values);
          for (final (i, p) in scene.parts.indexed) {
            if (p is m.Diagram) {
              final e = diagramExtent(p);
              extents[i] = extents[i]?.expandToInclude(e) ?? e;
            } else if (p is m.Bars && p.bars.isNotEmpty) {
              final top = p.bars.map((b) => b.value).reduce(math.max) * 1.1;
              bars[i] = math.max(bars[i] ?? 0, top);
            }
          }
        }
        return (extents, bars);
      });

  /// The scene of [step] laid out for [layout].
  Resolved resolved(
    int step,
    Map<String, double> values,
    StageLayout layout, {
    bool labels = true,
  }) {
    final key =
        '$step|${_key(values)}|${layout.width.toStringAsFixed(1)}x${layout.height.toStringAsFixed(1)}|${layout.contentBottom.toStringAsFixed(1)}|${layout.compact}|$labels';
    final hit = _resolved[key];
    if (hit != null) return hit;
    if (_resolved.length > 400) _resolved.clear();
    final (extents, bars) = _fit(values);
    return _resolved[key] = resolveScene(
      ResolveContext(
        visual: visual,
        layout: layout,
        values: values,
        extents: extents,
        barMax: bars,
        library: library,
      ),
      sceneAt(step, values),
      labels: labels,
    );
  }

  /// The drag rule for [handle]: a slider's track, or the path the grabbed
  /// thing takes as its input runs from its minimum to its maximum.
  GrabRule ruleFor(
    Handle handle,
    int step,
    Map<String, double> values,
    StageLayout layout,
  ) {
    final line = handle.lineTo;
    if (line != null) {
      return GrabRule.line(input: handle.input, from: line.$1, to: line.$2);
    }
    final others = {...values}..remove(handle.input);
    final key =
        '${handle.id}|$step|${_key(others)}|${layout.width.toStringAsFixed(1)}';
    return _paths.putIfAbsent(key, () {
      final spec = this.spec.input(handle.input);
      const n = 32;
      final points = <Offset>[], vals = <double>[];
      for (var k = 0; k <= n; k++) {
        final v = spec.clamp(spec.min + (spec.max - spec.min) * k / n);
        final at = resolved(
          step,
          {...values, handle.input: v},
          layout,
          labels: false,
        ).handleOf(handle.id);
        if (at != null) {
          points.add(at);
          vals.add(v);
        }
      }
      return GrabRule.path(input: handle.input, points: points, values: vals);
    });
  }

  /// The scene for the kit's [Stage].
  Widget build(SceneView view) {
    final values = {for (final i in visual.inputs) i.id: view.input(i.id)};
    final step = visual.steps.isEmpty
        ? 0
        : view.part.clamp(0, visual.steps.length - 1);
    final layout = view.layout;
    final cur = resolved(step, values, layout);
    var marks = cur.marks;
    var texts = cur.texts;
    final t = view.partTime / changeSeconds;
    if (step > 0 && t < 1 && !view.reducedMotion) {
      final prev = resolved(step - 1, values, layout);
      marks = tweenMarks(prev.marks, cur.marks, t);
      texts = tweenTexts(prev.texts, cur.texts, t);
    }
    final p = view.palette;
    return Stack(
      children: [
        Setting(
          visual.look,
          horizon: layout.contentBottom - 36,
          seed: visual.title.hashCode,
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(painter: MarkPainter(marks, p, view.ambient)),
          ),
        ),
        for (final x in texts)
          SceneText(
            x.text,
            x: x.x,
            y: x.y,
            anchor: x.anchor,
            role: x.role,
            color: textColor(p, x),
            maxWidth: x.maxWidth,
            maxLines: x.maxLines,
            opacity: x.opacity,
            size: roleSize(x.role) * x.scale,
            halo: !x.onObject,
          ),
        if (!layout.compact)
          for (final h in cur.handles)
            Grabbable(
              key: ValueKey('grab-${h.id}'),
              id: h.id,
              rule: ruleFor(h, step, values, layout),
              x: h.at.dx,
              y: h.at.dy,
              ringRadius: h.radius,
              reach: math.max(h.radius, 24),
              hint: h.hint,
              hintAnchor: Alignment.center,
              hintOffset:
                  (h.hintAt ?? h.at.translate(0, -h.radius - 20)) - h.at,
              child: SizedBox.square(dimension: h.radius * 2),
            ),
      ],
    );
  }

  /// The layouts the self check tries: a desktop window and a phone held
  /// sideways, both with the step bar.
  List<StageLayout> checkLayouts() => [
    for (final (size, dense) in [
      (const Size(1280 - 24, 800 - 24), false),
      (const Size(844 - 24, 390 - 24), true),
    ])
      StageLayout.fit(
        size,
        compact: false,
        reserveBottom: spec.stepped
            ? StepBar.heightFor(dense: dense) + (dense ? 8 : 14) + 10
            : 0,
      ),
  ];

  /// The self check: every step at the default input values and at each
  /// input's ends must build, be sound data, and lay out without overlaps on
  /// a desktop and a phone. Returns the problems, at most [limit].
  List<String> check({int limit = 12}) {
    final out = <String>[...checkVisual(visual)];
    if (out.isNotEmpty) return out.take(limit).toList();
    final variants = <(String, Map<String, double>)>[('', defaults)];
    for (final i in visual.inputs) {
      for (final v in [i.min, i.max]) {
        variants.add((' with ${i.id} = ${_n(v)}', {...defaults, i.id: v}));
      }
    }
    final seen = <String>{};
    void add(String s) {
      if (seen.add(s)) out.add(s);
    }

    for (final (label, values) in variants) {
      for (var s = 0; s < stepCount; s++) {
        final m.Scene scene;
        try {
          scene = sceneAt(s, values);
        } catch (e) {
          add('Step ${s + 1}$label: frame threw: $e');
          continue;
        }
        for (final x in checkScene(visual, scene, s, library: library)) {
          add(label.isEmpty ? x : x.replaceFirst(':', '$label:'));
        }
        if (out.length >= limit) return out.take(limit).toList();
        if (label.isNotEmpty) continue;
        for (final layout in checkLayouts()) {
          try {
            for (final x in resolved(s, values, layout).issues) {
              add(
                'Step ${s + 1}${layout.width < 1000 ? ' on a phone' : ''}: $x',
              );
            }
          } catch (e) {
            add('Step ${s + 1}: the scene could not be laid out: $e');
          }
        }
      }
      if (out.length >= limit) break;
    }
    return out.take(limit).toList();
  }

  static String _n(double v) =>
      v == v.roundToDouble() ? '${v.toInt()}' : v.toStringAsFixed(2);
}
