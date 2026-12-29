import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../covered.dart';
import '../../lesson_canvas.dart';
import '../../observatory.dart';
import '../../study.dart';
import '../engine.dart';
import 'art.dart';
import 'book.dart';
import 'diagram.dart';
import 'recap.dart';
import 'surface.dart';
import 'take.dart';
import 'tools.dart';

/// One continuous lesson surface, also usable without a server.
class NetworkDesk extends StatefulWidget {
  const NetworkDesk({
    super.key,
    this.book,
    this.prompt,
    this.hint,
    this.changed,
    this.leave,
    this.useResult,
    this.inLesson = false,
    this.request,
    this.arrival,
  });
  final NetworkBook? book;
  final String? prompt, hint;
  final VoidCallback? changed, leave;
  final ValueChanged<String>? useResult;
  final bool inLesson;
  final ({int turn, NetworkSetup setup, TutorDiagram? diagram})? request;

  /// Brings work from another device into [book], once for each new value and
  /// never while the learner is drawing or writing.
  final VoidCallback? arrival;

  @override
  State<NetworkDesk> createState() => _NetworkDeskState();
}

class _NetworkDeskState extends State<NetworkDesk>
    with SingleTickerProviderStateMixin {
  late final book = widget.book ?? NetworkBook();
  List<NetworkTake> get takes => book.takes;
  late final cameras = [for (final _ in takes) DeskCamera()];
  final editor = DeskEditor();
  final keys = FocusNode(debugLabel: 'desk');
  int get index => book.index;
  DeskCamera get camera => cameras[index];

  /// Which page a drawing is on. Turning to another page slides.
  final _pages = Map<NetworkTake, Object>.identity();
  Object _pageOf(NetworkTake take) => _pages[take] ??= Object();
  bool backwards = false;
  int leg = -1;
  bool compare = false, pan = false;
  bool get wrapping => LessonCanvas.of(context)?.keepGoing != null;

  /// All the work from further away, to compare it or at the end of a lesson.
  bool get overview => compare || wrapping && !_blank;

  bool get _blank =>
      takes.every((t) => t.sketch && t.ink.isEmpty && t.notes.isEmpty);
  String? selected, demonstration;
  late String message = widget.hint ?? '';
  List<String> path = const [];
  Offset? sender, tray;
  NetworkTake get take => takes[index];
  bool get still => MediaQuery.disableAnimationsOf(context);
  late final trip = AnimationController(vsync: this)..addListener(announce);
  final currentTab = GlobalKey();
  bool framed = false;

  final activePointers = <int>{};
  bool pending = false, arriving = false;
  @override
  void initState() {
    super.initState();
    editor.addListener(_scheduleRequest);
    arriving = widget.arrival != null;
    _scheduleRequest();
  }

  @override
  void didUpdateWidget(NetworkDesk old) {
    super.didUpdateWidget(old);
    if (widget.arrival != null && widget.arrival != old.arrival) {
      arriving = true;
      _scheduleRequest();
    }
    if (widget.request == null || widget.request == old.request) return;
    pending = true;
    _scheduleRequest();
  }

  void _released(PointerEvent event) {
    activePointers.remove(event.pointer);
    _scheduleRequest();
  }

  // Let the active stroke or note commit before deciding whether the
  // starting page is blank. Never take the canvas out from under a pen.
  void _scheduleRequest() {
    if (!pending && !arriving || editor.editing || activePointers.isNotEmpty) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || editor.editing || activePointers.isNotEmpty) return;
      if (arriving) _arrive();
      if (!pending) return;
      pending = false;
      final request = widget.request;
      if (request == null) return;
      final previous = take;
      String? hint;
      try {
        if (request.diagram case final diagram?) {
          if (!book.illustrate(request.turn, diagram)) return;
        } else {
          hint = book.prepare(request.setup, turn: request.turn);
        }
      } on Problem catch (error) {
        feedback(error.message);
        return;
      }
      while (cameras.length < takes.length) {
        cameras.add(DeskCamera());
      }
      if (previous != take) {
        frame(camera, take, take.sketch ? sketchArea : networkArea);
      }
      switchTake(index, hint: hint);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// Drawings that did not change keep their place on screen and their undo.
  void _arrive() {
    arriving = false;
    final before = Map.identity()..addAll(Map.fromIterables(takes, cameras));
    final open = take, pages = [...takes];
    setState(() {
      widget.arrival!();
      // It appears under the question, which stays where it is.
      for (final (i, page) in pages.indexed) {
        _pages[takes[i]] = _pageOf(page);
      }
      cameras.clear();
      for (final drawing in takes) {
        final known = before[drawing] as DeskCamera?;
        final camera = known ?? DeskCamera();
        if (known == null) {
          frame(camera, drawing, drawing.sketch ? sketchArea : networkArea);
        }
        cameras.add(camera);
      }
      if (take != open) stop();
    });
    revealTab();
  }

  void revealTab() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final tab = currentTab.currentContext;
      if (mounted && tab != null) {
        Scrollable.ensureVisible(
          tab,
          alignment: .5,
          duration: Duration(milliseconds: still ? 0 : 220),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  @override
  void dispose() {
    editor.dispose();
    keys.dispose();
    trip.dispose();
    super.dispose();
  }

  void stop() {
    trip.stop();
    path = const [];
    leg = -1;
    selected = null;
    demonstration = null;
    message = '';
  }

  void feedback(String words) => setState(() {
    stop();
    message = words;
  });
  void edit(VoidCallback action, String? words) {
    setState(() {
      stop();
      camera.generation++;
      try {
        action();
        widget.changed?.call();
        message = words ?? '';
      } on Problem catch (e) {
        message = e.message;
      }
    });
  }

  void announce() {
    if (path.isEmpty) return;
    final journey = [...path, ...path.reversed.skip(1)];
    final next = (trip.value * (journey.length - 1)).floor();
    if (leg == next) return;
    setState(() {
      leg = next;
      if (next == journey.length - 1) {
        message = 'Reply received · $next hops there and back';
        if (still) message += ' · ${path.join(" → ")}';
        if (demonstration != null) message += ' · $demonstration';
      } else {
        message =
            '${next < path.length - 1 ? "Request" : "Reply"} · ${journey[next]} → ${journey[next + 1]}';
      }
    });
  }

  void send({bool demo = false, Rect? area}) {
    if (!editor.finish()) return;
    String? explanation;
    if (demo && (takes.length > 1 || take.session.history.isNotEmpty)) {
      final failedLink = take.cables.any((c) => !c.enabled);
      if (!take.resilient) {
        final next = failedLink ? NetworkSetup.backup : NetworkSetup.relay;
        if (branch(next)) {
          fit(area!);
          explanation = take.hops == 2
              ? 'The direct cable is still shortest.'
              : 'Your earlier drawing is unchanged.';
        } else if (!take.canChallenge) {
          return;
        }
      }
      explanation ??= 'There’s already a route to follow.';
      demo = false;
    }
    feedback('');
    final devices = take.devices;
    for (final id in [take.from, take.to]) {
      if (!devices[id]!.online) {
        feedback('$id is off. Tap it twice for power options.');
        return;
      }
    }
    try {
      if (demo && !take.demonstrate()) {
        feedback('Add another server or turn one on to relay the request.');
        return;
      }
    } on Problem catch (e) {
      feedback(e.message);
      return;
    }
    camera.generation++;
    if (demo) widget.changed?.call();
    demonstration = explanation;
    path = take.route;
    if (path.isEmpty) {
      feedback('No route yet. Where does the path from ${take.from} break?');
      return;
    }
    if (still) {
      trip.value = 1;
      return;
    }
    trip.duration = Duration(milliseconds: take.hops * 840);
    trip.forward(from: 0);
  }

  void choose(String id) {
    final a = selected;
    if (a == id) {
      menu(id);
      return;
    }
    if (a != null) {
      edit(() => take.connect(a, id), '$a and $id are connected.');
      return;
    }
    setState(() {
      stop();
      selected = id;
    });
  }

  final matKey = GlobalKey();
  late Rect drawingArea;
  late Rect networkArea, sketchArea;

  RelativeRect anchor(Offset at) {
    final overlay =
        Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
    final canvas = matKey.currentContext!.findRenderObject()! as RenderBox;
    final p = canvas.localToGlobal(
      drawingArea.center + camera.pan + at * camera.scaleIn(drawingArea),
      ancestor: overlay,
    );
    return RelativeRect.fromRect(
      Rect.fromCenter(center: p, width: 20, height: 20),
      Offset.zero & overlay.size,
    );
  }

  Future<void> menu(String id) async {
    final original = take;
    final device = original.devices[id]!;
    PopupMenuItem<VoidCallback> action(
      IconData icon,
      String label,
      VoidCallback change, {
      Color color = cream,
    }) => PopupMenuItem(
      value: change,
      child: Row(
        children: [
          Icon(icon, color: color, size: 19),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: TextStyle(color: color, fontFamily: Study.reading),
            ),
          ),
        ],
      ),
    );
    final result = await showMenu<VoidCallback>(
      context: context,
      position: anchor(device.at),
      color: plum,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      items: [
        PopupMenuItem(
          enabled: false,
          child: Text(
            id,
            style: Study.of(context).title(19).copyWith(color: cream),
          ),
        ),
        action(
          Icons.power_settings_new_rounded,
          device.online ? 'Turn off' : 'Turn on',
          () => edit(
            () => take.power(id),
            '$id is ${device.online ? "off" : "on"}.',
          ),
          color: mint,
        ),
        for (final line in original.cables.where(
          (l) => l.a == id || l.b == id,
        )) ...[
          const PopupMenuDivider(),
          action(
            Icons.cable_rounded,
            '${line.enabled ? "Disable" : "Enable"} cable to ${line.a == id ? line.b : line.a}',
            () => edit(() => take.toggle(line), null),
          ),
          action(
            Icons.link_off_rounded,
            'Disconnect ${line.a == id ? line.b : line.a}',
            () => edit(
              () => take.remove(line.id),
              'Disconnected. Undo puts the cable back.',
            ),
            color: gold,
          ),
        ],
        if (id != original.from && id != original.to) ...[
          const PopupMenuDivider(),
          action(
            Icons.delete_outline_rounded,
            'Remove machine',
            () => edit(() => take.remove(id), '$id removed with its cables.'),
            color: gold,
          ),
        ],
      ],
    );
    if (mounted && take == original) {
      if (result == null) {
        feedback('');
      } else {
        result();
      }
    }
  }

  void add(Piece kind, Offset at) {
    if (kind == Piece.note) {
      editor.start(at);
      return;
    }
    edit(
      () => take.add(kind, at),
      'Drag the new ${kind.label.toLowerCase()} wherever you like.',
    );
  }

  Future<void> loop(String id, Offset center) async {
    if (take.sketch) return;
    final kind = await showDialog<Piece>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Turn this loop into a machine?'),
        children: [
          for (final kind in Piece.values.where((k) => k != Piece.note))
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, kind),
              child: Row(
                children: [
                  CustomPaint(
                    size: const Size(48, 34),
                    painter: PieceArt(kind),
                  ),
                  const SizedBox(width: 16),
                  Text(kind.label),
                ],
              ),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context),
            child: const Text('Keep my sketch'),
          ),
        ],
      ),
    );
    if (mounted && kind != null) {
      edit(() => take.add(kind, center, replace: id), null);
    }
  }

  void frame(DeskCamera target, NetworkTake drawing, Rect area) {
    final box = NetworkView(
      drawing,
      noteScale: MediaQuery.textScalerOf(context).scale(17) / 17,
    ).bounds.inflate(9);
    final base = DeskCamera().scaleIn(area);
    final scale = math.min(
      1.38,
      math.min(area.width / box.width, area.height / box.height),
    );
    target.generation++;
    target.zoom = scale / base;
    target.pan = -box.center * scale;
    target.placeWriting();
  }

  void fit(Rect area) {
    if (!editor.finish() || overview) return;
    setState(() {
      sender = tray = null;
      frame(camera, take, area);
      pan = false;
    });
  }

  void zoom(double by) {
    if (overview || !editor.finish()) return;
    setState(() => camera.magnify(by, Offset.zero));
  }

  bool branch([NetworkSetup? setup, bool blank = false]) {
    if (!editor.finish() || overview) return false;
    final old = camera;
    final count = takes.length;
    String? hint;
    try {
      if (setup == NetworkSetup.explore) {
        book.newNetwork();
      } else if (blank) {
        book.newSketch();
      } else if (setup == null) {
        book.duplicate();
      } else {
        hint = book.prepare(setup);
      }
    } on Problem catch (e) {
      feedback(e.message);
      return false;
    }
    if (takes.length == count) {
      feedback(hint ?? '');
      return false;
    }
    old.generation++;
    while (cameras.length < takes.length) {
      cameras.add(
        blank || setup == NetworkSetup.explore ? DeskCamera() : old.copy(),
      );
    }
    switchTake(book.index, hint: hint);
    return true;
  }

  void switchTake(int i, {bool compare = false, String? hint}) {
    if (!editor.finish()) return;
    setState(() {
      stop();
      camera.generation++;
      backwards = i < index;
      this.compare = compare;
      book.index = i;
      pan = false;
      message = hint ?? '';
    });
    widget.changed?.call();
    if (!compare) revealTab();
  }

  @override
  Widget build(BuildContext context) {
    final lesson = LessonCanvas.of(context);
    return PopScope(
      canPop: widget.leave == null,
      onPopInvokedWithResult: (popped, _) {
        if (popped || Covered.hides(context)) return;
        if (lesson?.dismiss case final dismiss?) {
          dismiss();
          return;
        }
        if (editor.editing) {
          editor.finish();
          return;
        }
        if (overview) {
          switchTake(index);
          return;
        }
        widget.leave?.call();
      },
      child: Material(
        color: lesson == null ? rim : mat,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) {
              final short = box.maxHeight < 480 && box.maxWidth >= 600,
                  narrow = box.maxWidth < 620;
              final phone = narrow && !short;
              final single = lesson != null && take.sketch && takes.length == 1;
              final head = lesson != null
                  ? (phone ? 92.0 : 52.0)
                  : short
                  ? 66.0
                  : phone
                  ? 142.0
                  : box.maxWidth < 890
                  ? 122.0
                  : 102.0;
              final foot = wrapping || single && !overview
                  ? 0.0
                  : lesson != null
                  ? 54.0
                  : short
                  ? 52.0
                  : phone
                  ? 62.0
                  : 76.0;
              final size = Size(
                box.maxWidth,
                math.max(100, box.maxHeight - head - foot),
              );
              final cover = CanvasCover.of(context);
              final covered = math.min(
                cover?.reply ?? 0.0,
                math.max(0.0, box.maxHeight - head - foot - 100),
              );
              // From the top of the board down to the answer.
              final readable =
                  box.maxHeight -
                  head -
                  covered -
                  math.max(foot, cover?.keyboard ?? 0) -
                  CanvasWriting.topIn(size) -
                  8;
              final shelf = phone
                  ? Size(math.min(size.width - 24, 392), 80)
                  : Size(short ? 82 : 112, math.min(size.height - 18, 398));
              final freeWidth =
                  size.width - (phone ? 0 : shelf.width + (short ? 16 : 36));
              final sendSize = Size(
                math.min(550, freeWidth - 16),
                short
                    ? 50
                    : phone
                    ? 58
                    : 72,
              );
              final shelfOrigin = phone
                  ? Offset(
                      (size.width - shelf.width) / 2,
                      size.height - shelf.height - 15,
                    )
                  : Offset(
                      size.width - shelf.width - (short ? 8 : 22),
                      (size.height - shelf.height) / 2,
                    );
              final sendOrigin = Offset(
                (freeWidth - sendSize.width) / 2,
                (phone
                        ? shelfOrigin.dy - 20
                        : size.height - (short ? 10 : 28)) -
                    sendSize.height,
              );
              final writingHeight = lesson == null
                  ? 0.0
                  : math.min(
                      size.height * (take.sketch ? .43 : .34),
                      phone ? 180.0 : 210.0,
                    );
              final inset = lesson == null
                  ? 0.0
                  : writingHeight + CanvasWriting.topIn(size) + 2;
              networkArea = Rect.fromLTRB(
                0,
                math.min(inset, math.max(0, sendOrigin.dy - 60)),
                freeWidth,
                math.max(60, sendOrigin.dy),
              );
              sketchArea = Rect.fromLTRB(0, inset, size.width, size.height);
              final area = take.sketch ? sketchArea : networkArea;
              drawingArea = area;
              if (!framed) {
                framed = true;
                if (widget.book != null) {
                  for (var i = 0; i < takes.length; i++) {
                    if (takes.length > 1 || takes[i].canUndo) {
                      frame(
                        cameras[i],
                        takes[i],
                        takes[i].sketch ? sketchArea : networkArea,
                      );
                    }
                  }
                  revealTab();
                }
              }
              return ListenableBuilder(
                listenable: editor,
                builder: (context, _) => CallbackShortcuts(
                  bindings: editor.editing
                      ? const {}
                      : {
                          for (final meta in [false, true])
                            for (final (key, action) in [
                              (LogicalKeyboardKey.keyZ, undo),
                              (LogicalKeyboardKey.digit0, () => fit(area)),
                              (LogicalKeyboardKey.equal, () => zoom(1.2)),
                              (LogicalKeyboardKey.minus, () => zoom(1 / 1.2)),
                            ])
                              SingleActivator(key, meta: meta, control: !meta):
                                  action,
                          const SingleActivator(
                            LogicalKeyboardKey.escape,
                          ): () =>
                              overview ? switchTake(index) : feedback(''),
                          // In a lesson these belong to the answer.
                          if (lesson == null) ...{
                            const SingleActivator(
                              LogicalKeyboardKey.digit0,
                            ): () =>
                                fit(area),
                            const SingleActivator(
                              LogicalKeyboardKey.equal,
                            ): () =>
                                zoom(1.2),
                            const SingleActivator(
                              LogicalKeyboardKey.minus,
                            ): () =>
                                zoom(1 / 1.2),
                          },
                        },
                  child: Focus(
                    focusNode: keys,
                    autofocus: lesson == null,
                    onKeyEvent: (node, event) => _typed(lesson, node, event),
                    child: Column(
                      children: [
                        SizedBox(
                          height: head,
                          child: header(context, box, area, short, phone),
                        ),
                        Expanded(
                          child: ClipRect(
                            child: ColoredBox(
                              key: matKey,
                              color: mat,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  DeskOverview(
                                    takes: List.of(takes),
                                    labels: List.of(book.labels),
                                    index: index,
                                    cameras: cameras,
                                    area: area,
                                    overview: overview,
                                    open: (i) {
                                      lesson?.keepGoing?.call();
                                      switchTake(i);
                                    },
                                    path: path,
                                    child: AnimatedSwitcher(
                                      duration: Duration(
                                        milliseconds: still ? 0 : 620,
                                      ),
                                      transitionBuilder: _slideTake,
                                      child: Listener(
                                        key: ObjectKey(_pageOf(take)),
                                        onPointerDown: (event) =>
                                            activePointers.add(event.pointer),
                                        onPointerUp: _released,
                                        onPointerCancel: _released,
                                        child: DeskSurface(
                                          claim: keys.requestFocus,
                                          writingHeight: lesson == null
                                              ? null
                                              // A question that needs more
                                              // room covers the drawing, so
                                              // it is never out of sight.
                                              : math.max(
                                                  60,
                                                  // The parts to pick from
                                                  // take what they need.
                                                  lesson.choosing
                                                      ? readable
                                                      : math.min(
                                                          readable,
                                                          size.height *
                                                              (take.sketch
                                                                  ? .8
                                                                  : .5),
                                                        ),
                                                ),
                                          take: take,
                                          camera: camera,
                                          area: area,
                                          panMode: pan,
                                          selected: selected,
                                          path: path,
                                          travel: trip,
                                          edit: edit,
                                          choose: choose,
                                          menu: menu,
                                          editor: editor,
                                          loop: loop,
                                          add: add,
                                          feedback: feedback,
                                          addNoteToReply: widget.useResult,
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (wrapping && overview)
                                    Positioned(
                                      left: phone ? 16 : 34,
                                      bottom: 4,
                                      child: LessonBird(size: phone ? 44 : 65),
                                    ),
                                  Positioned.fill(
                                    child: IgnorePointer(
                                      ignoring: overview || editor.editing,
                                      child: AnimatedSwitcher(
                                        duration: Duration(
                                          milliseconds: still ? 0 : 180,
                                        ),
                                        child: overview || editor.editing
                                            ? null
                                            : Stack(
                                                children: [
                                                  if (take.sketch &&
                                                      lesson == null)
                                                    Positioned(
                                                      right: 16,
                                                      bottom: 16,
                                                      child: SizedBox(
                                                        width: 124,
                                                        height: 48,
                                                        child: DeskKey(
                                                          'Add note',
                                                          () => place(
                                                            Piece.note,
                                                            area,
                                                          ),
                                                          icon: Icons
                                                              .note_add_outlined,
                                                        ),
                                                      ),
                                                    )
                                                  else if (!take.sketch) ...[
                                                    floating(
                                                      Size(
                                                        size.width,
                                                        size.height - covered,
                                                      ),
                                                      shelf,
                                                      tray ?? shelfOrigin,
                                                      (p) => tray = p,
                                                      (move) => PartsTray(
                                                        horizontal: phone,
                                                        move: move,
                                                        add: (kind) =>
                                                            place(kind, area),
                                                      ),
                                                    ),
                                                    floating(
                                                      Size(
                                                        size.width,
                                                        size.height - covered,
                                                      ),
                                                      sendSize,
                                                      sender ?? sendOrigin,
                                                      (p) => sender = p,
                                                      (move) => Sender(
                                                        take: take,
                                                        move: move,
                                                        send: send,
                                                        demo: () => send(
                                                          demo: true,
                                                          area: area,
                                                        ),
                                                        onEndpoints: (a, b) =>
                                                            edit(
                                                              () => take
                                                                  .endpoints(
                                                                    a,
                                                                    b,
                                                                  ),
                                                              null,
                                                            ),
                                                      ),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (foot > 0)
                          SizedBox(
                            height: foot,
                            child: footer(
                              context,
                              widget.inLesson ||
                                  box.maxWidth <
                                      (widget.useResult == null ? 790 : 960) ||
                                  MediaQuery.textScalerOf(context).scale(16) >
                                      20,
                            ),
                          ),
                        if (covered > 0) SizedBox(height: covered),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  void place(Piece kind, Rect area) {
    final scale = camera.scaleIn(area);
    final center = -camera.pan / scale;
    final view = NetworkView(take);
    for (final offset in [
      const Offset(0, 65),
      const Offset(-208, -92),
      const Offset(208, -92),
      Offset.zero,
    ]) {
      final at = center + offset;
      if (view.devices.values.every((d) => (d.at - at).distance > 135) &&
          view.notes.every((n) => (n.at - at).distance > 143)) {
        add(kind, at);
        return;
      }
    }
    add(kind, center);
  }

  Widget floating(
    Size size,
    Size tool,
    Offset at,
    ValueChanged<Offset> save,
    Widget Function(ValueChanged<Offset>) build,
  ) {
    Offset clamp(Offset p) => Offset(
      p.dx.clamp(0, math.max(0.0, size.width - tool.width)),
      p.dy.clamp(0, math.max(0.0, size.height - tool.height - 5)),
    );
    final p = clamp(at);
    return Positioned(
      left: p.dx,
      top: p.dy,
      width: tool.width,
      height: tool.height,
      child: build((delta) => setState(() => save(clamp(p + delta)))),
    );
  }

  /// A learner who just drew something can start typing right away.
  KeyEventResult _typed(LessonCanvas? lesson, FocusNode node, KeyEvent event) {
    final type = lesson?.type;
    final text = event.character;
    final pressed = HardwareKeyboard.instance;
    if (type == null ||
        !node.hasPrimaryFocus ||
        event is KeyUpEvent ||
        text == null ||
        text != ' ' && text.trim().isEmpty ||
        text.codeUnitAt(0) < 0x20 ||
        text.codeUnitAt(0) == 0x7f ||
        pressed.isControlPressed ||
        pressed.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    type(text);
    return KeyEventResult.handled;
  }

  void undo() {
    if (editor.finish() && take.canUndo && !overview) {
      edit(take.undo, 'Last change undone.');
    }
  }

  Widget header(
    BuildContext context,
    BoxConstraints box,
    Rect area,
    bool short,
    bool phone,
  ) {
    final lesson = LessonCanvas.of(context);
    final wide = box.maxWidth >= 890 || (short && box.maxWidth >= 600);
    final prompt = overview
        ? closingLine(takes)
        : take.sketch
        ? MediaQuery.sizeOf(context).width < 1000
              ? widget.prompt ?? 'Sketch your thinking'
              : 'Sketch your thinking'
        : widget.prompt ??
              (book.labels[index].startsWith('Cable failure')
                  ? 'Can the packet still get through?'
                  : 'How does a request get there and back?');
    final hint = overview
        ? 'Open a drawing to keep experimenting.'
        : selected != null
        ? 'Tap another machine to connect, or $selected again for options.'
        : message.isNotEmpty
        ? message
        : pan
        ? 'Drag to look around. Tap the hand to draw again.'
        : take.sketch
        ? 'Draw anywhere. Tap a note to edit it. Drag it to move it.'
        : 'Drag a socket to another machine. Draw a loop to add one.';
    final words = Row(
      children: [
        if (widget.leave != null || Navigator.canPop(context))
          BackButton(
            color: cream,
            onPressed: () {
              if (!editor.finish()) return;
              if (widget.leave != null) {
                widget.leave!();
              } else {
                Navigator.pop(context);
              }
            },
          ),
        if (!short) ...[
          SizedBox.square(
            dimension: phone ? 40 : 64,
            child: TutorBird(size: phone ? 38 : 59),
          ),
          SizedBox(width: phone ? 10 : 18),
        ],
        Expanded(
          child: Semantics(
            liveRegion: false,
            child: GestureDetector(
              onTap: () => showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  content: SingleChildScrollView(
                    child: Text('$prompt\n\n$hint'),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Close'),
                    ),
                  ],
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Flexible(
                    child: Text(
                      prompt,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Study.of(context)
                          .title(
                            short
                                ? 17
                                : phone
                                ? 19
                                : 25,
                          )
                          .copyWith(color: cream),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Flexible(
                    child: SizedBox(
                      height: phone ? 38 : null,
                      child: AnimatedSwitcher(
                        duration: Duration(milliseconds: still ? 0 : 200),
                        reverseDuration: Duration(milliseconds: still ? 0 : 85),
                        layoutBuilder: (child, previous) => Stack(
                          alignment: Alignment.centerLeft,
                          children: [...previous, ?child],
                        ),
                        child: Semantics(
                          key: ValueKey(hint),
                          liveRegion: !trip.isAnimating,
                          child: Text(
                            hint,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: message.isEmpty
                                  ? const Color(0xffc1dfdb)
                                  : mint,
                              fontSize: short
                                  ? 14
                                  : phone
                                  ? 15
                                  : 17,
                              height: 1.2,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
    Widget tool(
      IconData icon,
      String hint,
      VoidCallback? action, {
      bool active = false,
    }) => IconButton(
      visualDensity: short ? VisualDensity.compact : VisualDensity.standard,
      tooltip: hint,
      onPressed: action,
      color: active ? gold : cream,
      disabledColor: const Color(0xff779495),
      icon: Icon(icon, size: short ? 19 : 22),
    );
    final tools = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          toggled: pan,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: pan ? const Color(0xff315f63) : null,
            ),
            child: tool(
              Icons.pan_tool_outlined,
              'Move around the desk',
              () => setState(() {
                stop();
                pan = !pan;
              }),
              active: pan,
            ),
          ),
        ),
        tool(Icons.undo_rounded, 'Undo', take.canUndo ? undo : null),
        tool(Icons.fit_screen_rounded, 'Show whole drawing', () => fit(area)),
        if (lesson == null || !phone) ...[
          tool(Icons.remove_rounded, 'Zoom out', () => zoom(1 / 1.2)),
          tool(Icons.add_rounded, 'Zoom in', () => zoom(1.2)),
        ],
        if (lesson != null && take.sketch)
          tool(
            Icons.note_add_outlined,
            'Add note',
            () => place(Piece.note, area),
          ),
        if (lesson == null || !phone)
          tool(
            Icons.help_outline_rounded,
            take.sketch ? 'Drawing help' : 'Network help',
            help,
          ),
      ],
    );
    if (lesson != null) {
      final back = IconButton(
        tooltip: 'Leave lesson',
        color: cream,
        icon: const Icon(Icons.arrow_back_rounded),
        onPressed: () {
          if (editor.finish()) widget.leave?.call();
        },
      );
      final telling = !wrapping && (overview || message.isNotEmpty);
      final status = Semantics(
        liveRegion: message.isNotEmpty && !trip.isAnimating,
        child: telling
            ? Text(
                overview ? closingLine(takes) : message,
                // The bar keeps its height, so large letters get one line.
                maxLines: MediaQuery.textScalerOf(context).scale(14) > 18
                    ? 1
                    : 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: message.isEmpty ? cream : mint,
                  fontSize: phone ? 14 : 16,
                  height: 1.2,
                ),
              )
            : Tooltip(
                message: lesson.payment,
                child: Text(
                  lesson.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Study.of(
                    context,
                  ).title(phone ? 17 : 19).copyWith(color: cream),
                ),
              ),
      );
      final notebook = wrapping
          ? const SizedBox.shrink()
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // The shelf of drawings has its own.
                if (lesson.wrapUp != null &&
                    box.maxWidth >= 890 &&
                    takes.length == 1 &&
                    take.sketch)
                  TextButton(
                    onPressed: lesson.wrapUp,
                    child: const Text('Wrap up', style: TextStyle(color: mint)),
                  ),
                if (lesson.notebook != null)
                  TextButton(
                    onPressed: lesson.notebook,
                    child: const Text(
                      'Notebook',
                      style: TextStyle(color: mint),
                    ),
                  ),
              ],
            );
      final actions = FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            tools,
            if (takes.length == 1 && take.sketch)
              _actions(
                compact: true,
                helps: phone,
                wrapsUp: box.maxWidth < 890,
              ),
          ],
        ),
      );
      if (phone) {
        return Column(
          children: [
            SizedBox(
              height: 44,
              child: Row(
                children: [
                  back,
                  Expanded(child: status),
                  notebook,
                ],
              ),
            ),
            if (!overview) Expanded(child: actions),
          ],
        );
      }
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  back,
                  Expanded(child: status),
                ],
              ),
            ),
            if (!overview) Expanded(flex: 2, child: Center(child: actions)),
            Expanded(
              child: Align(alignment: Alignment.centerRight, child: notebook),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: phone || short ? 10 : 22,
        vertical: 4,
      ),
      child: wide
          ? Row(
              children: [
                Expanded(child: words),
                if (!overview) tools,
              ],
            )
          : Column(
              children: [
                Expanded(child: words),
                if (!overview) FittedBox(fit: BoxFit.scaleDown, child: tools),
              ],
            ),
    );
  }

  void help() => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('On this desk'),
      content: take.sketch
          ? const SingleChildScrollView(
              child: Text(
                'Draw with a finger, pencil or mouse. Scribble across a stroke four times to erase it. Tap a note to edit it or drag it to move it.\n\nPan with two fingers or the right mouse button. Pinch or scroll to zoom. Fit brings everything back.\n\nDuplicate keeps the original so you can try another idea.',
              ),
            )
          : const SingleChildScrollView(
              child: Text(
                'Drag a socket to another machine, or tap two machines. Tap the same machine twice for power and cable options.\n\n'
                'Draw in an empty space. Scribble across a cable or stroke four times to erase it. Tap a cable to disable it, enable it or disconnect it.\n\n'
                'Test a broken cable turns off one cable in a copy. Duplicate copies the drawing as it is. Both keep your original.\n\n'
                'Drag a tool by its dotted grip. Pan with two fingers or the right mouse button. Pinch or scroll to zoom. Fit brings everything back.\n\n'
                'In this model every machine can relay packets. The request takes the fewest active links and the reply retraces that path. Each crossing counts as one hop.',
              ),
            ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Back to the desk'),
        ),
      ],
    ),
  );

  void addResult() {
    if (editor.finish()) widget.useResult?.call(book.finding);
  }

  Future<void> removeDrawing() async {
    if (index == 0 || !editor.finish()) return;
    final removing = index;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Remove ${book.labels[removing]}?'),
        content: const Text('This deletes the drawing. You can’t undo it.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove', style: TextStyle(color: gold)),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || removing != index) return;
    stop();
    cameras.removeAt(removing);
    book.labels.removeAt(removing);
    takes.removeAt(removing);
    book.index = removing - 1;
    switchTake(book.index);
  }

  /// The menu also holds what a narrow bar has no room for.
  Widget _actions({
    bool compact = false,
    bool helps = false,
    bool wrapsUp = false,
  }) => PopupMenuButton<String>(
    tooltip: 'Drawing actions',
    color: plum,
    onSelected: (action) {
      switch (action) {
        case 'Duplicate':
          branch();
        case 'New network':
          branch(NetworkSetup.explore);
        case 'New sketch':
          branch(null, true);
        case 'Test a broken cable':
          branch(NetworkSetup.outage);
        case 'Add to reply':
          addResult();
        case 'Remove drawing':
          removeDrawing();
        case 'Drawing help' || 'Network help':
          help();
        case 'Wrap up':
          LessonCanvas.of(context)?.wrapUp?.call();
      }
    },
    itemBuilder: (_) => [
      for (final label in [
        if (take.canChallenge) 'Test a broken cable',
        'Duplicate',
        if (widget.inLesson || take.sketch) 'New sketch',
        if (widget.inLesson && take.sketch && widget.changed != null)
          'New network',
        if (!take.sketch && widget.useResult != null) 'Add to reply',
        if (index > 0) 'Remove drawing',
        if (helps) take.sketch ? 'Drawing help' : 'Network help',
        if (wrapsUp && LessonCanvas.of(context)?.wrapUp != null) 'Wrap up',
      ])
        PopupMenuItem(
          value: label,
          child: Text(label, style: const TextStyle(color: cream)),
        ),
    ],
    child: compact
        ? const SizedBox.square(
            dimension: 48,
            child: Icon(Icons.more_horiz_rounded, color: cream),
          )
        : const SizedBox(
            width: 96,
            height: 48,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Actions',
                      style: TextStyle(
                        color: mint,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    Icon(Icons.expand_more_rounded, color: mint, size: 18),
                  ],
                ),
              ),
            ),
          ),
  );

  Widget footer(BuildContext context, bool narrow) {
    if (overview) {
      return Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextButton.icon(
                onPressed: () => switchTake(index),
                icon: const Icon(Icons.arrow_back_rounded, color: mint),
                label: const Text(
                  'Back to drawing',
                  style: TextStyle(color: mint),
                ),
              ),
              if (!take.sketch && widget.useResult != null) ...[
                const SizedBox(width: 16),
                Text(book.labels[index], style: const TextStyle(color: cream)),
                const SizedBox(width: 10),
                SizedBox(
                  width: 140,
                  height: 44,
                  child: DeskKey(
                    'Add to reply',
                    () {
                      if (editor.finish()) widget.useResult!(book.finding);
                    },
                    color: gold,
                    icon: Icons.arrow_forward_rounded,
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: narrow ? 8 : 22),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var i = 0; i < takes.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(right: 5),
                      child: TextButton(
                        key: i == index ? currentTab : null,
                        onPressed: () => switchTake(i),
                        style: TextButton.styleFrom(
                          foregroundColor: i == index ? cream : mint,
                          backgroundColor: i == index
                              ? const Color(0xff315f63)
                              : null,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Semantics(
                          selected: i == index,
                          child: Text(book.labels[i]),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (narrow)
            _actions(helps: LessonCanvas.of(context) != null)
          else ...[
            if (take.canChallenge)
              TextButton.icon(
                onPressed: () => branch(NetworkSetup.outage),
                icon: const Icon(Icons.power_off_outlined, color: gold),
                label: const Text(
                  'Test a broken cable',
                  style: TextStyle(color: gold),
                ),
              ),
            if (index > 0)
              IconButton(
                tooltip: 'Remove drawing',
                icon: const Icon(Icons.delete_outline_rounded, color: cream),
                onPressed: removeDrawing,
              ),
            if (!take.sketch && widget.useResult != null)
              TextButton(
                onPressed: addResult,
                child: const Text(
                  'Add to reply',
                  style: TextStyle(color: cream),
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: TextButton.icon(
                onPressed: branch,
                icon: const Icon(Icons.copy_rounded, color: mint, size: 19),
                label: const Text('Duplicate', style: TextStyle(color: mint)),
              ),
            ),
          ],
          SizedBox(
            width: narrow ? 98 : 126,
            height: 44,
            child: DeskKey(
              'Wrap up',
              LessonCanvas.of(context)?.wrapUp ??
                  () => switchTake(index, compare: true),
              color: gold,
              icon: Icons.north_east_rounded,
            ),
          ),
        ],
      ),
    );
  }

  // Keep the shelf and sender within reach while the camera crosses the
  // seam between adjacent drawings. Both halves use the same clock.
  Widget _slideTake(Widget child, Animation<double> animation) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final leaving = animation.status == AnimationStatus.reverse;
        final t = Curves.easeInOutCubic.transform(animation.value);
        final side = backwards == leaving ? 1.0 : -1.0;
        return IgnorePointer(
          ignoring: leaving,
          child: FractionalTranslation(
            translation: Offset(side * (1 - t), 0),
            child: child,
          ),
        );
      },
    );
  }
}
