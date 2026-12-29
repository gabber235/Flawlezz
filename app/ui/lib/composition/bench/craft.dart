import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../study.dart';

/// Cut paper on a cutting mat, in the colors of the folded bird.
@immutable
class Craft {
  const Craft(this.dark);
  final bool dark;

  static Craft of(BuildContext context) => Craft(Study.of(context).dark);

  Color get desk => dark ? const Color(0xff241d3f) : const Color(0xffe9e0f3);
  Color get mat => dark ? const Color(0xff15494b) : const Color(0xff1c6d69);
  Color get matEdge => dark ? const Color(0xff0c3033) : const Color(0xff0f4c4b);
  Color get matLine => const Color(0xffa8e6d8);
  Color get sheet => dark ? const Color(0xffefe4d6) : const Color(0xfffffaf0);
  Color get sheetFold =>
      dark ? const Color(0xffcdbfb4) : const Color(0xffeadccb);
  Color get shadow => dark ? const Color(0x66060d18) : const Color(0x40142a3a);

  // Paper keeps its own color in both themes.
  static const cream = Color(0xfffff3dd);
  static const ink = Color(0xff35213b);
  static const inkSoft = Color(0xff66536b);
  static const gold = Color(0xffffb331);
  static const goldLight = Color(0xffffdc6a);
  static const goldDeep = Color(0xffd98324);
  static const coral = Color(0xfff5803b);
  static const coralDeep = Color(0xffc44836);
  static const plum = Color(0xff4d3a78);
  static const plumLight = Color(0xff8774c4);
  static const plumDeep = Color(0xff31244f);
  static const teal = Color(0xff168075);
  static const pencil = Color(0xff6b4bb0);

  static const wires = [
    (name: 'Coral', color: Color(0xffff8a5c)),
    (name: 'Gold', color: Color(0xffffc64d)),
    (name: 'Lavender', color: Color(0xffc9b6ff)),
    (name: 'Cream', color: Color(0xfffff0d6)),
    (name: 'Sky', color: Color(0xff8fd3ff)),
    (name: 'Rose', color: Color(0xffffa6c1)),
    (name: 'Lime', color: Color(0xffc8e86b)),
    (name: 'Copper', color: Color(0xffd99a6c)),
  ];
}

void fold(Canvas canvas, Color color, List<Offset> corners) =>
    canvas.drawPath(Path()..addPolygon(corners, true), Paint()..color = color);

/// Draws [text] centered on [at].
void letter(
  Canvas canvas,
  String text,
  Offset at, {
  required double size,
  required Color color,
  FontWeight weight = FontWeight.w700,
  TextScaler scaler = TextScaler.noScaling,
}) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: Study.reading,
        // The reading font is cut down to Latin and has no Ω.
        fontFamilyFallback: const [
          'packages/visual_kit/NotoSansFallback',
          'packages/visual_kit/NotoSansMath',
        ],
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: 1.1,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    ),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  )..layout();
  painter.paint(canvas, at - Offset(painter.width / 2, painter.height / 2));
  painter.dispose();
}

/// Follows one pointer from the first touch, ahead of any scrolling around it.
///
/// [onDown] returns false to refuse the pointer. A canceled pointer never
/// arrives at [onUp]. Positions are global because the grabbed thing can move.
class Grab extends StatefulWidget {
  const Grab({
    super.key,
    required this.onDown,
    required this.onMove,
    required this.onUp,
    required this.onCancel,
    this.cursor = SystemMouseCursors.grab,
    required this.child,
  });
  final bool Function(Offset position) onDown;
  final ValueChanged<Offset> onMove;
  final VoidCallback onUp, onCancel;
  final MouseCursor cursor;
  final Widget child;

  @override
  State<Grab> createState() => _GrabState();
}

class _GrabState extends State<Grab> {
  int? pointer;

  void _end(PointerEvent event, VoidCallback then) {
    if (event.pointer != pointer) return;
    pointer = null;
    then();
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: widget.cursor,
    child: RawGestureDetector(
      excludeFromSemantics: true,
      behavior: HitTestBehavior.opaque,
      gestures: {
        EagerGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
              EagerGestureRecognizer.new,
              (_) {},
            ),
      },
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) {
          if (pointer != null || event.buttons & kPrimaryButton == 0) return;
          if (widget.onDown(event.position)) pointer = event.pointer;
        },
        onPointerMove: (event) {
          if (event.pointer == pointer) widget.onMove(event.position);
        },
        onPointerUp: (event) => _end(event, widget.onUp),
        onPointerCancel: (event) => _end(event, widget.onCancel),
        child: widget.child,
      ),
    ),
  );
}
