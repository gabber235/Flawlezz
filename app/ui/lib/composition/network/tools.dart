import 'package:material_ui/material_ui.dart';

import '../../study.dart';
import 'art.dart';
import 'take.dart';

class DeskKey extends StatefulWidget {
  const DeskKey(
    this.label,
    this.press, {
    super.key,
    this.color = lilac,
    this.icon,
    this.size = 16,
  });
  final String label;
  final VoidCallback press;
  final Color color;
  final IconData? icon;
  final double size;
  @override
  State<DeskKey> createState() => _DeskKeyState();
}

class _DeskKeyState extends State<DeskKey> {
  bool down = false;
  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: Duration(
      milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 100,
    ),
    margin: EdgeInsets.only(top: down ? 3 : 0, bottom: down ? 0 : 3),
    decoration: BoxDecoration(
      color: widget.color,
      borderRadius: BorderRadius.circular(11),
      boxShadow: [
        BoxShadow(
          offset: Offset(0, down ? 1 : 4),
          color: Color.lerp(widget.color, plum, .45)!,
        ),
      ],
    ),
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: widget.press,
        onHighlightChanged: (v) => setState(() => down = v),
        borderRadius: BorderRadius.circular(11),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.label,
                    style: TextStyle(
                      fontFamily: Study.reading,
                      color: plum,
                      fontSize: widget.size,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (widget.icon != null)
                    Icon(widget.icon, size: widget.size + 2, color: plum),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _Tray extends StatelessWidget {
  const _Tray(this.child);
  final Widget child;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: plum,
      border: Border.all(color: const Color(0xff83799b)),
      borderRadius: BorderRadius.circular(21),
      boxShadow: const [
        BoxShadow(color: Color(0xff1a1d32), offset: Offset(0, 5)),
        BoxShadow(
          color: Color(0x40201631),
          blurRadius: 18,
          offset: Offset(0, 10),
        ),
      ],
    ),
    child: child,
  );
}

class _Grip extends StatelessWidget {
  const _Grip(this.move);
  final ValueChanged<Offset> move;
  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: SystemMouseCursors.move,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanUpdate: (d) => move(d.delta),
      child: const Center(
        child: Icon(
          Icons.drag_indicator_rounded,
          size: 22,
          color: Color(0xffaba0c4),
        ),
      ),
    ),
  );
}

class PartsTray extends StatelessWidget {
  const PartsTray({
    super.key,
    required this.horizontal,
    required this.add,
    required this.move,
  });
  final bool horizontal;
  final ValueChanged<Piece> add;
  final ValueChanged<Offset> move;

  @override
  Widget build(BuildContext context) => _Tray(
    Padding(
      padding: const EdgeInsets.all(5),
      child: Flex(
        direction: horizontal ? Axis.horizontal : Axis.vertical,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(width: 24, height: 24, child: _Grip(move)),
          for (final kind in Piece.values)
            Expanded(
              child: Draggable<Piece>(
                data: kind,
                dragAnchorStrategy: pointerDragAnchorStrategy,
                feedback: FractionalTranslation(
                  translation: const Offset(-.5, -.5),
                  child: CustomPaint(
                    size: const Size(95, 65),
                    painter: PieceArt(kind),
                  ),
                ),
                child: Semantics(
                  label: 'Add ${kind.label}',
                  button: true,
                  excludeSemantics: true,
                  onTap: () => add(kind),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      key: Key('add ${kind.label}'),
                      onTap: () => add(kind),
                      borderRadius: BorderRadius.circular(14),
                      hoverColor: const Color(0x22decfff),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: CustomPaint(
                                size: Size(
                                  horizontal ? 46 : 62,
                                  horizontal ? 30 : 40,
                                ),
                                painter: PieceArt(kind),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  kind.label,
                                  style: TextStyle(
                                    color: cream,
                                    fontFamily: Study.reading,
                                    fontSize: horizontal ? 14 : 16,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class Sender extends StatelessWidget {
  const Sender({
    super.key,
    required this.take,
    required this.onEndpoints,
    required this.move,
    required this.send,
    required this.demo,
  });
  final NetworkTake take;
  final ValueChanged<Offset> move;
  final void Function(String, String) onEndpoints;
  final VoidCallback send, demo;

  @override
  Widget build(BuildContext context) => _Tray(
    LayoutBuilder(
      builder: (context, box) {
        final small = box.maxWidth < 460;
        final size = small ? 14.0 : 17.0;
        Widget pick(bool start) {
          final value = start ? take.from : take.to;
          return Expanded(
            flex: 12,
            child: PopupMenuButton<String>(
              tooltip: start ? 'Send from' : 'Send to',
              position: PopupMenuPosition.under,
              color: plum,
              initialValue: value,
              onSelected: (id) {
                if (id == (start ? take.to : take.from)) {
                  onEndpoints(take.to, take.from);
                } else {
                  onEndpoints(start ? id : take.from, start ? take.to : id);
                }
              },
              itemBuilder: (_) => [
                for (final d in take.devices.values)
                  PopupMenuItem(
                    value: d.id,
                    child: Text(
                      d.online ? d.name : '${d.name} (off)',
                      style: const TextStyle(color: cream),
                    ),
                  ),
              ],
              child: Container(
                margin: const EdgeInsets.only(bottom: 3),
                padding: EdgeInsets.symmetric(horizontal: small ? 3 : 9),
                decoration: BoxDecoration(
                  color: lilac,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: const [
                    BoxShadow(color: Color(0xff9080ac), offset: Offset(0, 4)),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          value,
                          style: TextStyle(
                            color: plum,
                            fontSize: size,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    Icon(
                      Icons.expand_more_rounded,
                      size: small ? 14 : 20,
                      color: plum,
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return Padding(
          padding: EdgeInsets.fromLTRB(
            2,
            small ? 6 : 11,
            small ? 7 : 13,
            small ? 6 : 11,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(width: small ? 22 : 34, child: _Grip(move)),
              pick(true),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: small ? 2 : 6),
                child: Icon(
                  Icons.arrow_forward_rounded,
                  color: cream,
                  size: small ? 14 : 19,
                ),
              ),
              pick(false),
              SizedBox(width: small ? 5 : 12),
              Expanded(
                flex: 9,
                child: DeskKey(
                  'Send',
                  send,
                  color: gold,
                  icon: small ? null : Icons.north_east_rounded,
                  size: size,
                ),
              ),
              SizedBox(width: small ? 5 : 10),
              Expanded(flex: 12, child: DeskKey('Show me', demo, size: size)),
            ],
          ),
        );
      },
    ),
  );
}
