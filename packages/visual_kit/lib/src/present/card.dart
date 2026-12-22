import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../stage/palette.dart';
import '../stage/stage.dart';
import '../steps/controller.dart';
import 'player.dart';

/// A visual as a small object in the chat: the scene's compact form on the
/// stage, quietly alive, with no caption or step bar. A tap opens it full
/// screen with the step bar; closing returns here.
///
/// Events of both presentations arrive on [controller].
class VisualCard extends StatelessWidget {
  const VisualCard({
    super.key,
    required this.controller,
    required this.scene,
    this.aspectRatio = 16 / 10,
    this.palette,
  });

  final SceneController controller;
  final SceneBuilder scene;
  final double aspectRatio;
  final StagePalette? palette;

  @override
  Widget build(BuildContext context) {
    final p = palette ?? StagePalette.of(context);
    return Semantics(
      button: true,
      label: 'Open ${controller.spec.title} full screen',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: () => Navigator.of(
            context,
          ).push(VisualPlayer.route(controller: controller, scene: scene)),
          child: AspectRatio(
            aspectRatio: aspectRatio,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color:
                        (p.isNight
                                ? const Color(0xFF000000)
                                : const Color(0xFF603A10))
                            .withValues(alpha: p.isNight ? .35 : .16),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: SceneClock(
                controller: controller,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Stage(
                        controller: controller,
                        scene: scene,
                        compact: true,
                        radius: 20,
                        palette: p,
                      ),
                    ),
                    Positioned(
                      right: 10,
                      bottom: 10,
                      child: _OpenBadge(palette: p),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OpenBadge extends StatelessWidget {
  const _OpenBadge({required this.palette});
  final StagePalette palette;

  @override
  Widget build(BuildContext context) {
    final night = palette.isNight;
    return ClipOval(
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          width: 34,
          height: 34,
          color: night ? const Color(0x8C141240) : const Color(0xB3FFFFFF),
          child: CustomPaint(
            painter: _ExpandPainter(
              night ? const Color(0xFFFFFFFF) : palette.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _ExpandPainter extends CustomPainter {
  _ExpandPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..drawPath(
        Path()
          ..moveTo(c.dx + 1, c.dy - 6)
          ..lineTo(c.dx + 6, c.dy - 6)
          ..lineTo(c.dx + 6, c.dy - 1),
        p,
      )
      ..drawPath(
        Path()
          ..moveTo(c.dx - 1, c.dy + 6)
          ..lineTo(c.dx - 6, c.dy + 6)
          ..lineTo(c.dx - 6, c.dy + 1),
        p,
      )
      ..drawLine(c + const Offset(6, -6), c + const Offset(1.5, -1.5), p)
      ..drawLine(c + const Offset(-6, 6), c + const Offset(-1.5, 1.5), p);
  }

  @override
  bool shouldRepaint(_ExpandPainter old) => old.color != color;
}
