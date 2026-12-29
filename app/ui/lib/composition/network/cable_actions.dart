import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../study.dart';
import '../transfer/strokes.dart';
import 'art.dart';
import 'take.dart';

/// The closest point on a cable, so its actions point at the cable itself.
Offset nearestOn(List<Offset> points, Offset p) {
  var best = points.first;
  for (var i = 1; i < points.length; i++) {
    final a = points[i - 1], v = points[i] - a, d = p - a;
    final t = v.distanceSquared == 0
        ? 0.0
        : ((d.dx * v.dx + d.dy * v.dy) / v.distanceSquared).clamp(0.0, 1.0);
    final q = a + v * t;
    if ((q - p).distanceSquared < (best - p).distanceSquared) best = q;
  }
  return best;
}

/// Warm light under the cable whose actions are open or that has focus.
class CableGlow extends CustomPainter {
  const CableGlow(this.points, this.origin, this.scale, this.anchor);
  final List<Offset> points;
  final Offset origin;
  final double scale;
  final Offset? anchor;

  @override
  void paint(Canvas c, Size size) {
    c.translate(origin.dx, origin.dy);
    c.scale(scale);
    c.drawPath(
      strokePath(points),
      Paint()
        ..color = gold.withValues(alpha: .42)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 20,
    );
    if (anchor != null) {
      c.drawCircle(anchor!, 15, Paint()..color = gold);
    }
  }

  @override
  bool shouldRepaint(CableGlow old) => true;
}

enum _Slot { tail, card }

/// Actions for one cable, attached to the place the learner touched.
class CableActions extends StatelessWidget {
  const CableActions({
    super.key,
    required this.cable,
    required this.anchor,
    required this.room,
    required this.focus,
    required this.toggle,
    required this.disconnect,
    required this.close,
  });
  final Cable cable;
  final Offset anchor;
  final Rect room;
  final FocusNode focus;
  final VoidCallback toggle, disconnect, close;

  @override
  Widget build(BuildContext context) => CustomMultiChildLayout(
    delegate: _CardLayout(anchor, room),
    children: [
      LayoutId(
        id: _Slot.tail,
        child: IgnorePointer(
          child: Transform.rotate(
            angle: math.pi / 4,
            child: const SizedBox.square(
              dimension: 16,
              child: ColoredBox(color: plum),
            ),
          ),
        ),
      ),
      LayoutId(
        id: _Slot.card,
        child: TapRegion(
          onTapOutside: (_) => close(),
          child: CallbackShortcuts(
            bindings: {const SingleActivator(LogicalKeyboardKey.escape): close},
            child: Focus(
              canRequestFocus: false,
              skipTraversal: true,
              onFocusChange: (inside) {
                if (!inside) close();
              },
              child: Semantics(
                container: true,
                explicitChildNodes: true,
                label: 'Cable actions',
                child: _card(),
              ),
            ),
          ),
        ),
      ),
    ],
  );

  Widget _card() => Material(
    color: plum,
    elevation: 10,
    shadowColor: const Color(0xff081c2a),
    borderRadius: BorderRadius.circular(16),
    clipBehavior: Clip.antiAlias,
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              '${cable.a} to ${cable.b}${cable.enabled ? "" : " · off"}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: cream,
                fontFamily: Study.reading,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              _action(
                cable.enabled ? 'Disable' : 'Enable',
                Icons.cable_rounded,
                cable.enabled ? lilac : mint,
                toggle,
                focus,
              ),
              _action('Disconnect', Icons.link_off_rounded, gold, disconnect),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _action(
    String label,
    IconData icon,
    Color color,
    VoidCallback press, [
    FocusNode? node,
  ]) => TextButton.icon(
    focusNode: node,
    onPressed: press,
    style: TextButton.styleFrom(
      foregroundColor: color,
      minimumSize: const Size(48, 48),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
    ),
    icon: Icon(icon, size: 20),
    label: Text(label),
  );
}

class _CardLayout extends MultiChildLayoutDelegate {
  _CardLayout(this.anchor, this.room);
  final Offset anchor;
  final Rect room;

  @override
  void performLayout(Size size) {
    const gap = 22.0, edge = 6.0;
    final tail = layoutChild(_Slot.tail, const BoxConstraints());
    final card = layoutChild(
      _Slot.card,
      BoxConstraints(
        maxWidth: math.max(0, room.width - edge * 2),
        maxHeight: math.max(0, room.height - edge * 2),
      ),
    );
    final above = anchor.dy - gap - card.height >= room.top + edge;
    final left = (anchor.dx - card.width / 2)
        .clamp(
          room.left + edge,
          math.max(room.left + edge, room.right - card.width - edge),
        )
        .toDouble();
    final top = (above ? anchor.dy - gap - card.height : anchor.dy + gap)
        .clamp(
          room.top + edge,
          math.max(room.top + edge, room.bottom - card.height - edge),
        )
        .toDouble();
    positionChild(_Slot.card, Offset(left, top));
    final inset = math.min(card.width / 2, 24.0);
    final x = anchor.dx.clamp(left + inset, left + card.width - inset);
    final y = above ? top + card.height - 2 : top + 2;
    positionChild(
      _Slot.tail,
      Offset(x, y) - Offset(tail.width / 2, tail.height / 2),
    );
  }

  @override
  bool shouldRelayout(_CardLayout old) =>
      old.anchor != anchor || old.room != room;
}
