import 'package:flutter/widgets.dart';

import 'palette.dart';
import 'stage.dart';

/// Puts [child] in the scene so that its [anchor] point sits at ([x], [y])
/// in scene units. For example `anchor: Alignment.bottomCenter` stands an
/// object on a point of the ground.
class Place extends StatelessWidget {
  const Place({
    super.key,
    required this.x,
    required this.y,
    this.anchor = Alignment.center,
    required this.child,
  });

  final double x, y;
  final Alignment anchor;
  final Widget child;

  @override
  Widget build(BuildContext context) => Positioned(
    left: x,
    top: y,
    child: FractionalTranslation(
      translation: Offset(-(anchor.x + 1) / 2, -(anchor.y + 1) / 2),
      child: child,
    ),
  );
}

/// The text roles of a scene.
enum TextRole { caption, big, value, label, note }

/// Text placed in the scene: a caption, a value on an object, a label.
/// Its colour defaults to the stage's ink for the role. Text is always a real
/// widget, never painted, so the layout check can find and measure it.
class SceneText extends StatelessWidget {
  const SceneText(
    this.text, {
    super.key,
    required this.x,
    required this.y,
    this.anchor = Alignment.center,
    this.role = TextRole.label,
    this.color,
    this.maxWidth,
    this.maxLines = 1,
    this.opacity = 1,
    this.size,
    this.turn = 0,
    this.halo = true,
  });

  final String text;
  final double x, y;
  final Alignment anchor;
  final TextRole role;
  final Color? color;

  /// Wraps the text within this width (scene units), up to [maxLines] lines.
  final double? maxWidth;
  final int maxLines;
  final double opacity;

  /// Overrides the role's font size, in units.
  final double? size;

  /// Turns the text around its anchor point, in radians (a label along an
  /// upright edge is -pi / 2).
  final double turn;

  /// A soft glow in the stage's light behind the text. Off for text drawn on
  /// an object (a screen, a sign), where the sky's light would not reach.
  final bool halo;

  @override
  Widget build(BuildContext context) {
    final view = SceneView.of(context);
    final p = view.palette;
    final (style, ink) = switch (role) {
      TextRole.caption => (StageType.caption, p.ink),
      TextRole.big => (StageType.big, p.goldInk),
      TextRole.value => (StageType.value, p.ink),
      TextRole.label => (StageType.label, p.inkSoft),
      TextRole.note => (StageType.note, p.inkFaint),
    };
    Widget t = Text(
      text,
      maxLines: maxLines,
      softWrap: maxWidth != null,
      overflow: TextOverflow.visible,
      textAlign: anchor.x < 0
          ? TextAlign.left
          : anchor.x > 0
          ? TextAlign.right
          : TextAlign.center,
      style: style.copyWith(
        color: color ?? ink,
        fontSize: size,
        // A soft halo in the stage's own light keeps text readable over a
        // busy patch (a tree, a glow) without a box around it.
        shadows: halo
            ? [
                Shadow(color: p.halo, blurRadius: 10),
                Shadow(
                  color: p.halo.withValues(alpha: p.halo.a * .7),
                  blurRadius: 3,
                ),
              ]
            : null,
      ),
    );
    if (maxWidth != null) {
      t = ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth!),
        child: t,
      );
    }
    if (opacity < 1) t = Opacity(opacity: opacity.clamp(0, 1), child: t);
    if (turn != 0) {
      t = Transform.rotate(angle: turn, alignment: anchor, child: t);
    }
    return Place(x: x, y: y, anchor: anchor, child: t);
  }
}
