import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../lesson_canvas.dart';
import '../transfer/network_model.dart' show isLoop, boundsOf;
import 'art.dart';
import 'cable_actions.dart';
import 'note_editor.dart';
import 'take.dart';

export 'note_editor.dart' show DeskEditor;

class DeskCamera {
  int generation = 0;
  double zoom = 1;
  double scaleIn(Rect area) =>
      math.min(1.38, math.min(area.width / 660, area.height / 328)) * zoom;
  Offset pan = Offset.zero;
  // The initial fit defines the writing's natural size on this drawing.
  // Panning and zooming then use exactly the same transform as the ink.
  double _fitZoom = 1;
  Offset _fitPan = Offset.zero;
  Offset writingOffset = Offset.zero;
  double get writingScale => zoom / _fitZoom;

  void placeWriting() {
    _fitZoom = zoom;
    _fitPan = pan;
    writingOffset = Offset.zero;
  }

  Offset writingAt(Rect area, Offset home) =>
      area.center +
      pan +
      (home + writingOffset - area.center - _fitPan) * writingScale;

  (int, bool)? _words;

  /// New words come to where the learner is looking when they would be out of
  /// sight or too small to read there. The drawing does not move for them.
  void follow(LessonCanvas lesson, Rect area) {
    final words = (lesson.order, lesson.answered);
    if (_words == words) return;
    final first = _words == null;
    _words = words;
    if (first) return;
    final top = writingAt(area, CanvasWriting.home(area));
    final width = CanvasWriting.widthIn(area) * writingScale;
    final spare = width * .1;
    final readable = writingScale > .7 && writingScale < 1.6;
    final inView =
        top.dx - width / 2 > area.left - spare &&
        top.dx + width / 2 < area.right + spare &&
        top.dy > -8 &&
        top.dy < area.center.dy;
    if (!readable || !inView) placeWriting();
  }

  DeskCamera copy() => DeskCamera()
    .._words = _words
    ..zoom = zoom
    ..pan = pan
    .._fitZoom = _fitZoom
    .._fitPan = _fitPan
    ..writingOffset = writingOffset;

  void magnify(double factor, Offset focus) {
    final next = (zoom * factor).clamp(.24, 4.0);
    pan = focus - (focus - pan) * (next / zoom);
    zoom = next;
  }
}

/// One pointer owns an edit until release. A second pointer discards the
/// preview and hands both touches to the camera until both have lifted.
class DeskSurface extends StatefulWidget {
  const DeskSurface({
    super.key,
    required this.take,
    required this.camera,
    required this.area,
    required this.panMode,
    required this.selected,
    required this.path,
    required this.travel,
    required this.edit,
    required this.choose,
    required this.menu,
    required this.editor,
    required this.loop,
    required this.add,
    required this.feedback,
    this.addNoteToReply,
    this.writingHeight,
    this.claim,
  });
  final double? writingHeight;

  /// Takes the keyboard for the drawing, for example for Undo.
  final VoidCallback? claim;
  final NetworkTake take;
  final DeskCamera camera;
  final Rect area;
  final bool panMode;
  final String? selected;
  final List<String> path;
  final AnimationController travel;
  final void Function(VoidCallback, String?) edit;
  final void Function(String) choose, menu;
  final DeskEditor editor;
  final void Function(String, Offset) loop;
  final void Function(Piece, Offset) add;
  final ValueChanged<String> feedback;
  final ValueChanged<String>? addNoteToReply;
  @override
  State<DeskSurface> createState() => _DeskSurfaceState();
}

class _DeskSurfaceState extends State<DeskSurface> implements DeskEditHost {
  final pointers = <int, Offset>{};
  final points = <Offset>[];
  String? moving, wire, hover;
  int side = 1;
  bool panning = false, multi = false;
  Offset? start, at;
  final actions = FocusNode(debugLabel: 'cable actions');
  ({String id, Offset at})? opened;
  String? dismissed;
  DeskEditor get editor => widget.editor;
  @override
  NetworkTake get take => widget.take;
  DeskCamera get camera => widget.camera;
  int generation = 0;
  String? focused;
  double get noteScale => MediaQuery.textScalerOf(context).scale(17) / 17;
  double get scale => camera.scaleIn(widget.area);
  Offset get origin => widget.area.center + camera.pan;
  Offset world(Offset p) => (p - origin) / scale;
  Offset screen(Offset p) => origin + p * scale;
  double get hit => (19 / scale).clamp(18.0, 36.0);
  bool get dragged =>
      start != null && at != null && (at! - start!).distance * scale > 5;
  Device? near(Offset p, {String? except, double padding = 0}) {
    for (final d in take.devices.values.toList().reversed) {
      final delta = p - d.at;
      if (d.id != except &&
          delta.dx.abs() < d.kind.socket + hit + padding &&
          delta.dy.abs() < 55 + padding &&
          delta.dy > -48 - padding) {
        return d;
      }
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    editor
      ..attach(this)
      ..addListener(redraw);
  }

  @override
  void dispose() {
    editor
      ..removeListener(redraw)
      ..detach(this);
    actions.dispose();
    super.dispose();
  }

  void redraw() {
    if (mounted) setState(() {});
  }

  @override
  void commit(VoidCallback action, String? words) => widget.edit(action, words);

  /// The space left by the floating tools and the on-screen keyboard.
  Rect get room {
    final area = widget.area;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final box = context.findRenderObject() as RenderBox?;
    if (keyboard == 0 || box == null || !box.hasSize) return area;
    final bottom =
        MediaQuery.sizeOf(context).height -
        keyboard -
        box.localToGlobal(Offset.zero).dy;
    return Rect.fromLTRB(
      area.left,
      area.top,
      area.right,
      math.max(area.top + 48, bottom),
    );
  }

  void openCable(String id, Offset at) {
    if (widget.selected != null) widget.feedback('');
    setState(() => opened = (id: id, at: at));
    actions.requestFocus();
  }

  void closeCable() {
    if (mounted && opened != null) setState(() => opened = null);
  }

  void toggleCable(Cable line) {
    closeCable();
    widget.edit(
      () => take.toggle(line),
      '${line.a} to ${line.b} · cable ${line.enabled ? "off" : "on"}',
    );
  }

  void disconnect(Cable line) {
    closeCable();
    widget.edit(
      () => take.remove(line.id),
      '${line.a} and ${line.b} disconnected. Undo puts the cable back.',
    );
  }

  void clear() {
    moving = wire = null;
    start = at = null;
    points.clear();
  }

  void down(PointerDownEvent e) {
    // Keep the note before this touch reads the camera generation. Otherwise
    // the commit would cancel the gesture that caused it.
    editor.finish();
    widget.claim?.call();
    setState(() {
      dismissed = pointers.isEmpty ? opened?.id : null;
      opened = null;
      pointers[e.pointer] = e.localPosition;
      if (pointers.length > 1) {
        multi = true;
        clear();
        return;
      }
      generation = camera.generation;
      panning =
          widget.panMode ||
          e.buttons & (kSecondaryMouseButton | kMiddleMouseButton) != 0;
      if (panning) return;
      final p = world(e.localPosition);
      start = at = p;
      for (final n in take.notes.reversed) {
        if (noteBounds(n, noteScale).contains(p)) {
          moving = n.id;
          return;
        }
      }
      final d = near(p);
      if (d != null) {
        side = p.dx < d.at.dx ? -1 : 1;
        if ((p - socket(d, side)).distance < hit) {
          wire = d.id;
        } else {
          moving = d.id;
        }
      } else {
        points.add(p);
      }
    });
  }

  void move(PointerMoveEvent e) {
    if (!pointers.containsKey(e.pointer)) return;
    setState(() {
      final old = pointers.values.toList();
      pointers[e.pointer] = e.localPosition;
      if (multi) {
        if (pointers.length != 2) return;
        final now = pointers.values.toList();
        final before = (old.first + old.last) / 2;
        final after = (now.first + now.last) / 2;
        final span = (old.first - old.last).distance;
        if (span > 1) {
          camera.magnify(
            (now.first - now.last).distance / span,
            before - widget.area.center,
          );
        }
        camera.pan += after - before;
      } else if (panning) {
        camera.pan += e.localDelta;
      } else if (start != null) {
        at = world(e.localPosition);
        if (points.isNotEmpty &&
            (points.last - at!).distance * scale > 1.5 &&
            points.length < 12000) {
          points.add(at!);
        }
      }
    });
  }

  void up(PointerEvent e) {
    if (pointers.remove(e.pointer) == null) return;
    if (pointers.isNotEmpty) return;
    if (generation == camera.generation &&
        !multi &&
        !panning &&
        start != null &&
        e is PointerUpEvent) {
      at = world(e.localPosition);
      finish();
    }
    setState(() {
      multi = panning = false;
      clear();
    });
  }

  void finish() {
    final end = at!, p = start!;
    final id = moving ?? wire;
    if (id != null) {
      final n = take.notes.where((n) => n.id == id).firstOrNull;
      if (!dragged) {
        if (n != null) {
          editor.start(n.at, note: n);
        } else {
          widget.choose(id);
        }
      } else if (wire != null) {
        final target = near(end, except: id, padding: 12);
        if (target != null) {
          widget.edit(
            () => take.connect(id, target.id),
            '$id and ${target.name} are connected.',
          );
        } else {
          widget.feedback('Release the cable over another machine.');
        }
      } else {
        final initial = n?.at ?? take.devices[id]!.at;
        widget.edit(() => take.move(id, initial + end - p), null);
      }
      return;
    }
    final view = NetworkView(take);
    points.add(end);
    if (!dragged && points.every((a) => (a - p).distance * scale < 7)) {
      Offset? at;
      String? cable;
      for (final MapEntry(:key, :value) in view.wires.entries) {
        final q = nearestOn(value, p);
        if ((q - p).distance * scale <= 16 &&
            (at == null || (q - p).distance < (at - p).distance)) {
          at = q;
          cable = key;
        }
      }
      if (cable != null) {
        if (cable != dismissed) openCable(cable, at!);
        return;
      }
      widget.feedback('');
      return;
    }
    final source = near(p, padding: 26), dest = near(end, padding: 26);
    if (source != null && dest != null && source.id != dest.id) {
      widget.edit(
        () => take.connect(source.id, dest.id),
        'Cable connected. Try sending a packet.',
      );
      return;
    }
    for (final entry in {...view.wires, ...view.ink}.entries) {
      if (scratched(points, entry.value)) {
        widget.edit(
          () => take.remove(entry.key),
          'Removed. Undo puts it back.',
        );
        return;
      }
    }
    final stroke = List<Offset>.of(points);
    String? mark;
    widget.edit(() => mark = take.draw(stroke), null);
    if (mark != null && isLoop(stroke)) {
      widget.loop(mark!, boundsOf(stroke).centre);
    }
  }

  Offset? get moved {
    if (moving == null || !dragged) return null;
    final initial =
        take.devices[moving]?.at ??
        take.notes.where((n) => n.id == moving).firstOrNull?.at;
    return initial == null ? null : initial + at! - start!;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (LessonCanvas.of(context) case final lesson?) {
      camera.follow(lesson, widget.area);
    }
  }

  @override
  void didUpdateWidget(DeskSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.editor != editor) {
      oldWidget.editor
        ..removeListener(redraw)
        ..detach(this);
      editor
        ..attach(this)
        ..addListener(redraw);
    }
    if (oldWidget.take != take ||
        take.cables.every((line) => line.id != opened?.id)) {
      opened = null;
    }
    if (generation != camera.generation ||
        oldWidget.take != take ||
        oldWidget.panMode != widget.panMode ||
        oldWidget.area != widget.area ||
        (moving != null && !take.session.parts.containsKey(moving)) ||
        (wire != null && !take.session.parts.containsKey(wire))) {
      clear();
      multi = pointers.isNotEmpty;
    }
  }

  @override
  Widget build(BuildContext context) {
    final view = NetworkView(
      take,
      moving: moving,
      at: moved,
      noteScale: noteScale,
    );
    final writing = editor.showsOn(this);
    if (writing) view.notes.removeWhere((n) => n.id == editor.note?.id);
    final cable = view.cables.where((l) => l.id == opened?.id).firstOrNull;
    final anchor = cable == null
        ? null
        : nearestOn(view.wires[cable.id]!, opened!.at);
    final glow = view.wires[cable?.id ?? focused];
    final target = wire == null ? null : near(at!, except: wire, padding: 12);
    final preview = wire == null
        ? points
        : cord(
            socket(view.devices[wire]!, side),
            target == null
                ? at!
                : socket(
                    target,
                    view.devices[wire]!.at.dx <= target.at.dx ? -1 : 1,
                  ),
            side,
          );
    return DragTarget<Piece>(
      onAcceptWithDetails: (d) {
        final box = context.findRenderObject()! as RenderBox;
        widget.add(d.data, world(box.globalToLocal(d.offset)));
      },
      builder: (context, _, _) => Stack(
        fit: StackFit.expand,
        children: [
          MouseRegion(
            cursor: widget.panMode
                ? SystemMouseCursors.grab
                : hover != null
                ? SystemMouseCursors.click
                : SystemMouseCursors.precise,
            onExit: (_) {
              if (mounted && hover != null) setState(() => hover = null);
            },
            onHover: (e) {
              final id = near(world(e.localPosition))?.id;
              if (hover != id) setState(() => hover = id);
            },
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: down,
              onPointerMove: move,
              onPointerCancel: up,
              onPointerUp: up,
              onPointerSignal: (e) {
                if (e is PointerScrollEvent && pointers.isEmpty) {
                  GestureBinding.instance.pointerSignalResolver.register(e, (
                    _,
                  ) {
                    setState(
                      () => camera.magnify(
                        math.exp(-e.scrollDelta.dy * .0017),
                        e.localPosition - widget.area.center,
                      ),
                    );
                  });
                }
              },
              onPointerPanZoomStart: (_) => pinch = 1,
              onPointerPanZoomUpdate: (e) => setState(() {
                camera.magnify(
                  e.scale / pinch,
                  e.localPosition - widget.area.center,
                );
                pinch = e.scale;
                camera.pan += e.panDelta;
              }),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CustomPaint(painter: DeskGrid(origin, scale)),
                  if (glow != null)
                    CustomPaint(
                      painter: CableGlow(glow, origin, scale, anchor),
                    ),
                  RepaintBoundary(
                    child: CustomPaint(
                      painter: MatArt(
                        view,
                        origin,
                        scale,
                        pending: preview,
                        wiring: wire != null,
                        highlight: wire ?? moving ?? widget.selected,
                        hover: focused ?? hover,
                        target: target?.id,
                        path: widget.path,
                        travel: widget.travel,
                        textScale:
                            (MediaQuery.textScalerOf(context).scale(1) *
                                    .84 /
                                    scale)
                                .clamp(1.0, 1.4),
                      ),
                    ),
                  ),
                  for (final d in view.devices.values) ...[
                    Positioned.fromRect(
                      rect: Rect.fromCenter(
                        center: screen(d.at),
                        width: d.kind.socket * 2 * scale,
                        height: 80 * scale,
                      ),
                      child: Semantics(
                        key: Key('device ${d.id}'),
                        selected: widget.selected == d.id,
                        button: true,
                        label: '${d.name}, ${d.online ? "on" : "off"}',
                        onTap: () => widget.choose(d.id),
                        onLongPress: () => widget.menu(d.id),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: focused == d.id
                                ? Border.all(color: mint, width: 3)
                                : null,
                          ),
                          child: reachable(d.id, () => widget.choose(d.id)),
                        ),
                      ),
                    ),
                    for (final side in [-1, 1])
                      Positioned.fromRect(
                        rect: Rect.fromCenter(
                          center: screen(socket(d, side)),
                          width: 24,
                          height: 24,
                        ),
                        child: SizedBox(key: Key('socket ${d.id} $side')),
                      ),
                  ],
                  for (final l in view.cables)
                    Positioned.fromRect(
                      rect: Rect.fromCenter(
                        center: screen(middle(view.wires[l.id]!)),
                        width: 48,
                        height: 48,
                      ),
                      child: Semantics(
                        key: Key('cable ${l.id}'),
                        button: true,
                        label:
                            'Cable from ${l.a} to ${l.b}, ${l.enabled ? "on" : "off"}',
                        onTap: () => openCable(l.id, middle(view.wires[l.id]!)),
                        child: reachable(
                          l.id,
                          () => openCable(l.id, middle(view.wires[l.id]!)),
                        ),
                      ),
                    ),
                  for (final n in view.notes)
                    Positioned.fromRect(
                      rect: Rect.fromPoints(
                        screen(noteBounds(n, noteScale).topLeft),
                        screen(noteBounds(n, noteScale).bottomRight),
                      ),
                      child: Semantics(
                        key: Key('note ${n.id}'),
                        button: true,
                        label: 'Note: ${n.text}',
                        hint: 'Edit',
                        onTap: () => editor.start(n.at, note: n),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(9 * scale),
                            border: focused == n.id
                                ? Border.all(color: mint, width: 3)
                                : null,
                          ),
                          child: reachable(
                            n.id,
                            () => editor.start(n.at, note: n),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (widget.writingHeight case final height?)
            Offstage(
              offstage: writing,
              child: CanvasWriting(
                lesson: LessonCanvas.of(context)!,
                height: height,
                clear: widget.area.top - CanvasWriting.home(widget.area).dy,
                drawn:
                    !take.sketch ||
                    take.ink.isNotEmpty ||
                    take.notes.isNotEmpty,
                area: widget.area,
                zoom: camera.writingScale,
                position: (point) => camera.writingAt(widget.area, point),
                move: (offset) => setState(() {
                  camera.writingOffset = offset == null
                      ? Offset.zero
                      : camera.writingOffset + offset;
                }),
              ),
            ),
          if (cable != null)
            CableActions(
              cable: cable,
              anchor: screen(anchor!),
              room: widget.area,
              focus: actions,
              toggle: () => toggleCable(cable),
              disconnect: () => disconnect(cable),
              close: closeCable,
            ),
          if (writing)
            StickyEditor(
              key: ValueKey(editor.note?.id),
              editor: editor,
              scale: scale,
              origin: origin,
              room: room,
              addToReply: widget.addNoteToReply,
            ),
        ],
      ),
    );
  }

  Offset middle(List<Offset> points) => points[points.length ~/ 2];

  /// Keyboard access for something painted on the mat.
  Widget reachable(String id, VoidCallback open) => Focus(
    onFocusChange: (v) {
      if (mounted) setState(() => focused = v ? id : null);
    },
    onKeyEvent: (_, event) {
      if (event is KeyDownEvent &&
          (event.logicalKey == LogicalKeyboardKey.enter ||
              event.logicalKey == LogicalKeyboardKey.space)) {
        open();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    },
    child: const ColoredBox(color: Colors.transparent),
  );

  double pinch = 1;
}
