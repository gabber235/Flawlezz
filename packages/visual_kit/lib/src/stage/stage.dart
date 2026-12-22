import 'package:flutter/widgets.dart';

import '../steps/controller.dart';
import 'palette.dart';

/// The size of the scene in scene units, the coordinates a scene draws in.
///
/// A scene is always [height] units tall (600 full screen, 300 as a compact
/// chat object); its [width] follows the screen's shape. Text and objects are
/// sized in units, so they scale with the stage, within limits that keep text
/// readable on a phone.
@immutable
class StageLayout {
  const StageLayout({
    required this.width,
    required this.height,
    required this.contentBottom,
    required this.scale,
    required this.compact,
  });

  /// Computes the layout for a stage of [size] logical pixels. [reserveBottom]
  /// pixels at the bottom are covered by controls (the step bar); scene
  /// content stays above [contentBottom].
  factory StageLayout.fit(
    Size size, {
    required bool compact,
    double reserveBottom = 0,
  }) {
    final scale = compact
        ? size.height / compactUnits
        : (size.height / fullUnits).clamp(minScale, maxScale);
    final w = size.width / scale, h = size.height / scale;
    return StageLayout(
      width: w,
      height: h,
      contentBottom: h - reserveBottom / scale,
      scale: scale,
      compact: compact,
    );
  }

  /// The nominal height of a full scene and of a compact object, in units.
  static const fullUnits = 600.0, compactUnits = 300.0;

  /// Below this a phone's text would be too small; above it a big screen's
  /// text would shout.
  static const minScale = .8, maxScale = 1.2;

  final double width, height;

  /// Where scene content must end so the step bar does not cover it.
  final double contentBottom;

  /// Logical pixels per scene unit.
  final double scale;

  /// The small chat presentation: a clean object, no caption or step bar.
  final bool compact;

  /// Horizontal margin that keeps content in a readable column on very wide stages.
  double get side => ((width - 1240) / 2).clamp(36.0, double.infinity);

  double get left => side;
  double get right => width - side;
  Size get size => Size(width, height);
}

/// What a scene builder gets: the layout, the palette and the live state.
/// A scene is a function of this view; it holds no state of its own.
class SceneView {
  SceneView({
    required this.controller,
    required this.layout,
    required this.palette,
  });

  final SceneController controller;
  final StageLayout layout;
  final StagePalette palette;

  /// The view of the nearest enclosing stage.
  static SceneView of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<SceneScope>();
    assert(scope != null, 'SceneView.of called outside a Stage');
    return scope!.view;
  }

  bool get compact => layout.compact;
  bool get reducedMotion => controller.reducedMotion;
  bool get isNight => palette.isNight;

  /// Seconds of ambient life: drifting clouds, twinkling stars. Stands still
  /// under reduced motion.
  double get ambient => controller.reducedMotion ? 0 : controller.time;

  int get part => controller.part;
  double get partTime => controller.partTime;
  double get partProgress => controller.partProgress;
  bool get finished => controller.finished;
  double input(String id) => controller.input(id);
  bool grabbing(String id) => controller.grabbing == id;
}

/// Gives the widgets of a scene its [SceneView].
class SceneScope extends InheritedWidget {
  const SceneScope({super.key, required this.view, required super.child});
  final SceneView view;

  @override
  bool updateShouldNotify(SceneScope old) => true;
}

/// Builds a scene from the view. In a tutor program this is the top level
/// function the host calls each frame.
typedef SceneBuilder = Widget Function(SceneView view);

/// The stage a visual plays on: a rounded window onto the scene, lit for the
/// time of day of the app theme. The scene inside is drawn in scene units
/// (see [StageLayout]) and rebuilt whenever the controller changes.
class Stage extends StatelessWidget {
  const Stage({
    super.key,
    required this.controller,
    required this.scene,
    this.compact = false,
    this.reserveBottom = 0,
    this.radius = 28,
    this.palette,
  });

  final SceneController controller;
  final SceneBuilder scene;
  final bool compact;

  /// Pixels at the bottom covered by controls laid over the stage.
  final double reserveBottom;
  final double radius;

  /// Overrides the palette the app theme would pick.
  final StagePalette? palette;

  @override
  Widget build(BuildContext context) {
    final p = palette ?? StagePalette.of(context);
    // Its own layer: the scene repaints every frame without the page around
    // it, and the layout check reads the stage's pixels from it.
    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: ColoredBox(
          color: p.skyBottom,
          child: LayoutBuilder(
            builder: (context, box) {
              final layout = StageLayout.fit(
                box.biggest,
                compact: compact,
                reserveBottom: reserveBottom,
              );
              return FittedBox(
                fit: BoxFit.fill,
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: layout.width,
                  height: layout.height,
                  child: ListenableBuilder(
                    listenable: controller,
                    builder: (context, _) {
                      final view = SceneView(
                        controller: controller,
                        layout: layout,
                        palette: p,
                      );
                      return SceneScope(
                        view: view,
                        child: DefaultTextStyle(
                          style: StageType.label.copyWith(color: p.ink),
                          child: scene(view),
                        ),
                      );
                    },
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
