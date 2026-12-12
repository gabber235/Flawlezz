import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:visual_kit/visual_kit.dart';

/// Screen sizes the goldens are taken at.
const phoneLandscape = Size(844, 390);
const desktop = Size(1280, 800);

final stageKey = GlobalKey(debugLabel: 'stage');

/// Shows [scene] full size in [palette] at [size], with the stage wrapped in
/// a repaint boundary under [stageKey] so it can be checked and captured.
Future<SceneController> pumpPlayer(
  WidgetTester tester, {
  required VisualSpec spec,
  required SceneBuilder scene,
  required Size size,
  required StagePalette palette,
  SceneController? controller,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final c = controller ?? SceneController(spec);
  addTearDown(c.dispose);
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(size: size),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: StageTheme(
          palette: palette,
          child: ColoredBox(
            color: palette.isNight
                ? const Color(0xFF12112E)
                : const Color(0xFFF6F4FF),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: RepaintBoundary(
                key: stageKey,
                child: VisualPlayer(controller: c, scene: scene),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return c;
}

/// Moves the scene on by [seconds] in small steps, as frames would.
Future<void> play(
  WidgetTester tester,
  SceneController c,
  double seconds,
) async {
  var left = seconds;
  while (left > 0) {
    final dt = left < 1 / 30 ? left : 1 / 30;
    c.advance(dt);
    left -= dt;
  }
  await tester.pump();
}

/// The stage's own render box (its repaint boundary), without the step bar
/// laid over it: what the layout check reads.
RenderBox stageBox(WidgetTester tester) => tester.renderObject<RenderBox>(
  find
      .descendant(
        of: find.byType(Stage),
        matching: find.byType(RepaintBoundary),
      )
      .first,
);
