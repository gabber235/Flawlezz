// What the main screen directions share: the type families, the lesson's
// visual and its controller.
import 'package:flutter/widgets.dart';
import 'package:visual_kit/scenes/projectile.dart';
import 'package:visual_kit/visual_kit.dart';

/// The bundled families. Lexend and Fredoka come from the visual kit; the
/// serif is bundled with the catalogue.
TextStyle lexend(double size, Color color, {FontWeight? weight, double? h}) =>
    TextStyle(
      fontFamily: 'Lexend',
      package: StageType.package,
      fontFamilyFallback: StageType.fallback,
      fontSize: size,
      fontWeight: weight ?? FontWeight.w400,
      height: h ?? 1.45,
      color: color,
    );

TextStyle fredoka(double size, Color color, {FontWeight? weight, double? h}) =>
    TextStyle(
      fontFamily: 'Fredoka',
      package: StageType.package,
      fontFamilyFallback: StageType.fallback,
      fontSize: size,
      fontWeight: weight ?? FontWeight.w500,
      height: h ?? 1.25,
      color: color,
    );

TextStyle plexSerif(
  double size,
  Color color, {
  FontWeight? weight,
  double? h,
  bool italic = false,
}) => TextStyle(
  fontFamily: 'IBMPlexSerif',
  fontFamilyFallback: [
    'packages/${StageType.package}/NotoSansFallback',
    'packages/${StageType.package}/NotoSansMath',
  ],
  fontSize: size,
  fontWeight: weight ?? FontWeight.w400,
  fontStyle: italic ? FontStyle.italic : FontStyle.normal,
  height: h ?? 1.6,
  color: color,
);

/// Holds the lesson visual's controller for as long as the screen shows and
/// hands out its card.
class LessonVisual extends StatefulWidget {
  const LessonVisual({super.key, required this.builder});
  final Widget Function(
    BuildContext context,
    Widget Function({double aspect}) card,
  )
  builder;

  @override
  State<LessonVisual> createState() => _LessonVisualState();
}

class _LessonVisualState extends State<LessonVisual> {
  late final SceneController _c = SceneController(projectile);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(
    context,
    ({double aspect = 16 / 10}) =>
        VisualCard(controller: _c, scene: projectileScene, aspectRatio: aspect),
  );
}

/// Whether the screen is wide enough for a side by side layout.
bool isWide(BoxConstraints c) => c.maxWidth >= 760;
