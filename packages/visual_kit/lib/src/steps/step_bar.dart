import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../stage/palette.dart';
import 'controller.dart';

/// The one standard step control: a glass bar docked at the bottom of the
/// stage with a segment per part, then previous, play or pause, next, and the
/// part's name.
///
/// A part plays and waits at its end; next then glows. Previous and next run
/// the scene quickly to the chosen part instead of jumping. Past segments are
/// full. Keyboard handling (Space, Left, Right) lives in the player around it.
class StepBar extends StatelessWidget {
  const StepBar({
    super.key,
    required this.controller,
    this.dense = false,
    this.palette,
  });

  final SceneController controller;

  /// Smaller buttons and no part name, for phones.
  final bool dense;
  final StagePalette? palette;

  /// The height the bar takes, for stages that keep content above it.
  static double heightFor({required bool dense}) => dense ? 74 : 90;

  @override
  Widget build(BuildContext context) {
    final p = palette ?? StagePalette.of(context);
    final night = p.isNight;
    final ink = night ? const Color(0xFFFFFFFF) : p.ink;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final c = controller;
        final last = c.isLast;
        final waiting = c.finished && !c.catchingUp;
        final mainIcon = waiting && last
            ? _Glyph.again
            : (c.paused || waiting)
            ? _Glyph.play
            : _Glyph.pause;
        final mainLabel = waiting && last
            ? 'Play again'
            : waiting
            ? 'Next part'
            : c.paused
            ? 'Play'
            : 'Pause';
        final ready = waiting && !last && !c.auto;
        final pulse = c.reducedMotion
            ? 0.0
            : .5 - .5 * math.cos(c.time * 2 * math.pi / 1.6);
        final size = dense ? 40.0 : 44.0, mainSize = dense ? 46.0 : 52.0;

        return Semantics(
          container: true,
          label: 'Step through the visual',
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: night
                      ? const Color(0x8C141240)
                      : const Color(0xA6FFFFFF),
                  borderRadius: BorderRadius.circular(22),
                  border: Border(
                    top: BorderSide(
                      color: const Color(
                        0xFFFFFFFF,
                      ).withValues(alpha: night ? .18 : .8),
                    ),
                  ),
                ),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    12,
                    dense ? 8 : 10,
                    12,
                    dense ? 6 : 8,
                  ),
                  child: IntrinsicWidth(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ConstrainedBox(
                          constraints: const BoxConstraints(minWidth: 180),
                          child: Row(
                            children: [
                              for (var k = 0; k < c.partCount; k++) ...[
                                if (k > 0) const SizedBox(width: 5),
                                Expanded(
                                  child: _Segment(
                                    fill: c.segmentFill(k),
                                    past: k < c.shownPart,
                                    track: ink.withValues(
                                      alpha: night ? .18 : .14,
                                    ),
                                    now: p.gold,
                                    done: p.mint,
                                    label: 'Go to ${c.spec.parts[k].name}',
                                    onTap: () => c.seek(k),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        SizedBox(height: dense ? 6 : 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _RoundButton(
                              glyph: _Glyph.prev,
                              label: 'Previous part',
                              size: size,
                              fill: ink.withValues(alpha: night ? .12 : .08),
                              ink: ink,
                              onTap: c.shownPart == 0 ? null : c.previous,
                            ),
                            const SizedBox(width: 10),
                            _RoundButton(
                              glyph: mainIcon,
                              label: mainLabel,
                              size: mainSize,
                              fill: p.gold,
                              ink: p.onGold,
                              onTap: c.playPause,
                            ),
                            const SizedBox(width: 10),
                            _RoundButton(
                              glyph: _Glyph.next,
                              label: 'Next part',
                              size: size,
                              fill: ink.withValues(alpha: night ? .12 : .08),
                              ink: ink,
                              glow: ready ? pulse : null,
                              glowColor: p.gold,
                              onTap: last ? null : c.next,
                            ),
                            if (!dense) ...[
                              const SizedBox(width: 12),
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 220,
                                ),
                                child: Semantics(
                                  liveRegion: true,
                                  child: Text(
                                    c.spec.parts[c.shownPart].name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: StageType.control.copyWith(
                                      color: ink.withValues(alpha: .92),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.fill,
    required this.past,
    required this.track,
    required this.now,
    required this.done,
    required this.label,
    required this.onTap,
  });

  final double fill;
  final bool past;
  final Color track, now, done;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        // A taller touch area than the thin bar it shows.
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: SizedBox(
            height: 5,
            child: CustomPaint(
              painter: _SegmentPainter(
                fill.clamp(0, 1),
                track,
                past ? done : now,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _SegmentPainter extends CustomPainter {
  _SegmentPainter(this.fill, this.track, this.color);
  final double fill;
  final Color track, color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(size.height / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, r),
      Paint()..color = track,
    );
    if (fill > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, 0, size.width * fill, size.height),
          r,
        ),
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_SegmentPainter old) =>
      old.fill != fill || old.track != track || old.color != color;
}

enum _Glyph { prev, next, play, pause, again }

class _RoundButton extends StatefulWidget {
  const _RoundButton({
    required this.glyph,
    required this.label,
    required this.size,
    required this.fill,
    required this.ink,
    required this.onTap,
    this.glow,
    this.glowColor,
  });

  final _Glyph glyph;
  final String label;
  final double size;
  final Color fill, ink;
  final VoidCallback? onTap;

  /// Pulse 0 to 1 of the ready glow, or null for none.
  final double? glow;
  final Color? glowColor;

  @override
  State<_RoundButton> createState() => _RoundButtonState();
}

class _RoundButtonState extends State<_RoundButton> {
  bool _down = false, _hover = false, _focus = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final glow = widget.glow;
    final fill = _hover && enabled
        ? Color.lerp(widget.fill, widget.ink, .1)!
        : widget.fill;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      excludeSemantics: true,
      child: FocusableActionDetector(
        enabled: enabled,
        mouseCursor: enabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        onShowHoverHighlight: (v) => setState(() => _hover = v),
        onShowFocusHighlight: (v) => setState(() => _focus = v),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) => widget.onTap?.call(),
          ),
        },
        child: GestureDetector(
          onTapDown: enabled ? (_) => setState(() => _down = true) : null,
          onTapCancel: () => setState(() => _down = false),
          onTapUp: (_) => setState(() => _down = false),
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: _down ? .9 : 1,
            duration: const Duration(milliseconds: 180),
            curve: const Cubic(.3, 1.35, .5, 1),
            child: Opacity(
              opacity: enabled ? 1 : .3,
              child: Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: fill,
                  border: _focus
                      ? Border.all(color: const Color(0xFFFFC53D), width: 2)
                      : null,
                  boxShadow: [
                    if (glow != null)
                      BoxShadow(
                        color: widget.glowColor!.withValues(alpha: .28 * glow),
                        spreadRadius: 8 * glow,
                      ),
                  ],
                ),
                child: CustomPaint(
                  painter: _GlyphPainter(widget.glyph, widget.ink),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.glyph, this.color);
  final _Glyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // Glyphs are drawn on a 24 unit grid, 20 px across, centred.
    final s = 20 / 24;
    canvas
      ..translate(size.width / 2 - 10, size.height / 2 - 10)
      ..scale(s);
    final fill = Paint()..color = color;
    switch (glyph) {
      case _Glyph.prev:
        canvas.drawPath(_chevron(flip: true), fill);
      case _Glyph.next:
        canvas.drawPath(_chevron(flip: false), fill);
      case _Glyph.play:
        canvas.drawPath(
          Path()
            ..moveTo(8.5, 5)
            ..lineTo(19.2, 11.2)
            ..quadraticBezierTo(20.3, 12, 19.2, 12.8)
            ..lineTo(8.5, 19)
            ..quadraticBezierTo(7.6, 19.4, 7.6, 18.4)
            ..lineTo(7.6, 5.6)
            ..quadraticBezierTo(7.6, 4.6, 8.5, 5)
            ..close(),
          fill,
        );
      case _Glyph.pause:
        canvas
          ..drawRRect(
            RRect.fromLTRBR(6.5, 5, 10.5, 19, const Radius.circular(1.6)),
            fill,
          )
          ..drawRRect(
            RRect.fromLTRBR(13.5, 5, 17.5, 19, const Radius.circular(1.6)),
            fill,
          );
      case _Glyph.again:
        final st = Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
        canvas
          ..drawArc(
            Rect.fromCircle(center: const Offset(12, 12), radius: 7),
            math.pi * 1.25,
            math.pi * 1.6,
            false,
            st,
          )
          ..drawPath(
            Path()
              ..moveTo(5, 4)
              ..lineTo(5, 8)
              ..lineTo(9, 8),
            st,
          );
    }
  }

  Path _chevron({required bool flip}) {
    final p = Path()
      ..moveTo(9.4, 5.6)
      ..lineTo(15.4, 11.3)
      ..quadraticBezierTo(16.1, 12, 15.4, 12.7)
      ..lineTo(9.4, 18.4)
      ..quadraticBezierTo(8.6, 19, 8, 18.3)
      ..quadraticBezierTo(7.5, 17.6, 8.2, 16.9)
      ..lineTo(13.2, 12)
      ..lineTo(8.2, 7.1)
      ..quadraticBezierTo(7.5, 6.4, 8, 5.7)
      ..quadraticBezierTo(8.6, 5, 9.4, 5.6)
      ..close();
    if (!flip) return p;
    return p.transform(
      (Matrix4.identity()
            ..translateByDouble(24, 0, 0, 1)
            ..scaleByDouble(-1, 1, 1, 1))
          .storage,
    );
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.color != color;
}
