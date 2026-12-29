import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../home_palette.dart';
import '../../lesson_key.dart';
import '../../study.dart';
import '../engine.dart';
import 'frame.dart';
import 'network_model.dart';
import 'network_scene.dart';
import 'strokes.dart';

/// A network the learner draws. The tutor gives the marks a meaning and keeps
/// every line, mistaken ones included, so the learner can test them.
class NetworkStudy extends StatefulWidget {
  const NetworkStudy({super.key});

  @override
  State<NetworkStudy> createState() => _NetworkStudyState();
}

enum _Tool { draw, erase, move }

class _NetworkStudyState extends State<NetworkStudy>
    with SingleTickerProviderStateMixin {
  final lesson = NetworkLesson();
  final _name = TextEditingController();
  late final _trip = AnimationController(vsync: this);
  var _tool = _Tool.draw;
  String? _selected;

  /// Whether everything on the sheet is also listed as controls.
  var _listing = false;

  /// The route the last packet took. Any change to it retires the result.
  List<String>? _taken;
  var _sent = false;
  List<String>? _backup;
  List<Ends> _testedLinks = [];
  (String?, String?)? _testedPair;

  // The drag in hand.
  String _stroke = '';
  final _points = <Offset>[];
  Offset _start = Offset.zero;
  Machine? _machine;
  ({Link link, bool start})? _end;

  @override
  void initState() {
    super.initState();
    lesson.desk.addListener(_changed);
  }

  void _changed() {
    if (!lesson.hasMachines && _tool == _Tool.move) _tool = _Tool.draw;
    if (lesson.empty && !lesson.desk.session.dragging) _tool = _Tool.draw;
    if (!lesson.desk.session.dragging &&
        (!lesson.desk.has('goal') ||
            (_backup != null &&
                (_backup!.first != lesson.from ||
                    _backup!.last != lesson.to ||
                    _backup!.any((id) => !lesson.desk.has(id)))))) {
      _backup = null;
    }
    if (_sent &&
        (!listEquals(lesson.route, _taken) ||
            _testedPair != (lesson.from, lesson.to) ||
            !listEquals(_testedLinks, [
              for (final link in lesson.links) link.ends,
            ]))) {
      _trip.stop();
      _sent = false;
    }
    if (_selected case final id? when !lesson.desk.has(id)) _selected = null;
  }

  @override
  void dispose() {
    _trip.dispose();
    _name.dispose();
    lesson.desk.dispose();
    super.dispose();
  }

  void _send() {
    lesson.desk.returnToWork();
    setState(() {
      _testedLinks = [for (final link in lesson.links) link.ends];
      _testedPair = (lesson.from, lesson.to);
      _taken = lesson.route;
      _sent = true;
    });
    final hops = (_taken?.length ?? 1) - 1;
    if (hops == 0) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _trip.value = 1;
    } else {
      _trip
        ..duration = Duration(milliseconds: 950 * hops)
        ..forward(from: 0);
    }
  }

  void _select(String? id) => setState(() {
    _selected = id;
    _name.text = lesson.machines[id]?.name ?? '';
  });

  void _grab(Offset at) {
    _start = at;
    _machine = null;
    _end = null;
    _points
      ..clear()
      ..add(at);
    if (_tool == _Tool.draw) {
      _stroke = lesson.desk.fresh('mark');
    } else if (_tool == _Tool.move) {
      final machines = lesson.machines;
      for (final link in lesson.links) {
        final placed = link.placed(machines);
        if ((placed.first - at).distance < 38) _end = (link: link, start: true);
        if ((placed.last - at).distance < 38) _end = (link: link, start: false);
      }
      if (_end == null) _machine = _under(at);
    }
    lesson.desk.beginGesture();
  }

  Machine? _under(Offset at) => lesson.machines.values
      .where((machine) => (machine.centre - at).distance < machine.radius)
      .lastOrNull;

  String? _lineUnder(Offset at) {
    final machines = lesson.machines;
    return lesson.links
        .where((link) => touchesStroke(link.placed(machines), at, 28))
        .lastOrNull
        ?.id;
  }

  /// Erase just one mark, even if a drag crosses several connections.
  String? _eraseTarget() {
    final marks = lesson.ink.entries.toList().reversed;
    for (final at in _points) {
      for (final mark in marks) {
        if (touchesStroke(mark.value, at, 24)) {
          return mark.key;
        }
      }
      final id = _lineUnder(at) ?? _under(at)?.id;
      if (id != null) return id;
    }
    return null;
  }

  void _drag(Offset at) {
    _points.add(at);
    if (_tool == _Tool.draw) {
      lesson.previewStroke(_stroke, _points);
    } else if (_end case (:final link, :final start)?) {
      lesson.previewEnd(link, start: start, at: at);
    } else if (_machine case final machine?) {
      lesson.previewMove(machine, at - _start);
    }
  }

  void _drop() {
    final at = _points.last;
    if (_tool == _Tool.erase) {
      return lesson.endErase(_eraseTarget());
    }
    // A press that stays put points at something instead of drawing.
    if (_points.every((p) => (p - _start).distance < 14)) {
      lesson.desk.endGesture(cancel: true);
      return _select(_under(at)?.id ?? _lineUnder(at));
    }
    if (_tool == _Tool.draw) {
      lesson.endStroke(_stroke, _points);
    } else if (_end case (:final link, :final start)?) {
      lesson.dropEnd(link, start: start, at: at);
    } else {
      lesson.desk.endGesture();
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([lesson.desk, _trip]),
    builder: (context, _) {
      final ready = lesson.hasMachines;
      final report = _sent && (_taken == null || _trip.isCompleted)
          ? lesson.report(backup: _backup)
          : null;
      return LayoutBuilder(
        builder: (context, box) {
          // Leave room for the route, tools and tutor even before the first
          // stroke. Labelling a sketch must not resize it mid-experiment.
          final width = (box.maxHeight - 320) * sheetWidth / sheetHeight;
          return DeskFrame(
            desk: lesson.desk,
            topic: 'How machines reach each other',
            opening:
                report?.title ??
                (_backup != null
                    ? 'What if the middle machine goes offline?'
                    : ready
                    ? 'Which way will the packet go?'
                    : 'How would you link these machines?'),
            resolved: report?.solved ?? false,
            next: report != null && report.solved && _backup == null
                ? LessonKey(
                    label: 'Try a backup',
                    icon: Icons.alt_route_rounded,
                    onPressed: () {
                      if (lesson.desk.session.dragging) return;
                      lesson.desk.returnToWork();
                      setState(() {
                        _sent = false;
                        _backup = _taken;
                        _tool = _Tool.draw;
                      });
                    },
                  )
                : null,
            guidance: report != null
                ? Text(report.detail)
                : ready && _tool == _Tool.draw
                ? Text(
                    _backup != null
                        ? 'Add a route around it, then send another packet.'
                        : 'Send a packet to test the links. Tap a machine to rename it.',
                  )
                : DeskGuidance(_tool, const {
                    _Tool.draw:
                        'Draw the laptop, web server and database as circles. Join them with lines.',
                    _Tool.erase: 'Tap a mark to erase it. Undo brings it back.',
                    _Tool.move:
                        'Drag a machine or pull the end of a line to another machine.',
                  }),
            maxWidth: width.clamp(650, 940),
            hasUndoTool: true,
            measures: {
              if (lesson.from != null) 'Steps': const Ref('route', 'hops'),
            },
            scene: MouseRegion(
              cursor: _tool == _Tool.move
                  ? SystemMouseCursors.move
                  : SystemMouseCursors.precise,
              child: _sheet(context),
            ),
            controls: [
              if (_backup == null && lesson.desk.has('goal'))
                _line(context, 'Goal · ${lesson.desk.text('goal', 'text')}'),
              _tools(context),

              if (ready) ...[
                if (lesson.machines[_selected] case final machine?)
                  _editor(context, machine)
                else if (lesson.links
                        .where((link) => link.id == _selected)
                        .firstOrNull
                    case final link?)
                  _linkEditor(context, link),
                if (_listing) ...[_travel(context), _lines(context)],
              ],
            ],
            asks: [
              if (ready)
                (
                  label: 'Give me a hint',
                  onAsk: () => lesson.askForHint(backup: _backup != null),
                ),
            ],
          );
        },
      );
    },
  );

  /// The drawing and what the last packet did, in words.
  String get _description => [
    'Your drawing.',
    if (lesson.ink.isNotEmpty)
      '${lesson.ink.length} ${lesson.ink.length == 1 ? 'mark' : 'marks'}.',
    for (final machine in lesson.machines.values) '${machine.name}.',
    for (final link in lesson.links) '${_linkName(link)}.',
    if (_sent)
      _taken == null
          ? 'No unbroken line leads from ${lesson.nameOf(lesson.from!)} to '
                '${lesson.nameOf(lesson.to!)}.'
          : 'The packet went ${_taken!.map(lesson.nameOf).join(', then ')}.',
  ].join(' ');

  String _linkName(Link link) {
    String end(String? id) => id == null ? 'a loose end' : lesson.nameOf(id);
    return '${end(link.ends.from)} to ${end(link.ends.to)}';
  }

  Widget _sheet(BuildContext context) {
    final study = Study.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final scale = box.maxWidth / sheetWidth;
        Offset sheet(Offset local) => Offset(
          (local.dx / scale).clamp(0, sheetWidth),
          (local.dy / scale).clamp(0, sheetHeight),
        );
        final desk = lesson.desk;
        return Semantics(
          liveRegion: _sent,
          label: _description,
          child: Container(
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: study.rim, width: 1.5),
            ),
            child: RawGestureDetector(
              key: const Key('network sheet'),
              gestures: {
                GrabRecognizer:
                    GestureRecognizerFactoryWithHandlers<GrabRecognizer>(
                      () => GrabRecognizer(grabs: (_) => false),
                      (grab) => grab
                        ..grabs = ((_) => !desk.session.dragging)
                        ..onStart = ((e) => _grab(sheet(e.localPosition)))
                        ..onUpdate = ((e) => _drag(sheet(e.localPosition)))
                        ..onEnd = ((_) => _drop())
                        ..onCancel = () {
                          desk.endGesture(cancel: true);
                        },
                    ),
              },
              child: ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: CustomPaint(
                  size: Size(box.maxWidth, sheetHeight * scale),
                  painter: NetworkPainter(
                    study: study,
                    lesson: lesson,
                    selected: _selected,
                    packet: _sent && _taken != null ? _trip.value : null,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _tools(BuildContext context) {
    final desk = lesson.desk;
    final ready = lesson.hasMachines;
    final busy = desk.session.dragging;
    final tools = DeskSwitch<_Tool>(
      options: [
        (value: _Tool.draw, label: 'Draw', icon: Icons.edit_outlined),
        (
          value: _Tool.erase,
          label: 'Erase',
          icon: Icons.auto_fix_normal_outlined,
        ),
        if (ready)
          (value: _Tool.move, label: 'Move', icon: Icons.open_with_rounded),
      ],
      selected: _tool,
      onChanged: (tool) {
        if (busy) return;
        setState(() {
          _selected = null;
          _tool = tool;
        });
      },
    );
    final compact = MediaQuery.sizeOf(context).width < 560;
    final editStyle = TextButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 6),
    );
    final history = Wrap(
      spacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        TextButton.icon(
          style: editStyle,
          icon: compact ? null : const Icon(Icons.undo_rounded),
          label: const Text('Undo'),
          onPressed: desk.canUndoMine ? desk.undoMine : null,
        ),
        TextButton.icon(
          style: editStyle,
          icon: compact ? null : const Icon(Icons.delete_outline_rounded),
          label: const Text('Clear'),
          onPressed: lesson.empty || busy ? null : lesson.clearSheet,
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
        final wide = box.maxWidth >= 646 * scale;
        final action = lesson.empty
            ? LessonKey(
                icon: compact ? null : Icons.gesture_rounded,
                label: 'Use an example',
                onPressed: busy
                    ? null
                    : () {
                        _tool = _Tool.draw;
                        lesson.drawExample();
                      },
              )
            : ready
            ? Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Semantics(
                    expanded: _listing,
                    child: LessonKey(
                      icon: _listing
                          ? Icons.expand_less_rounded
                          : Icons.tune_rounded,
                      tooltip: _listing ? 'Close' : 'Route and parts',
                      onPressed: () => setState(() => _listing = !_listing),
                    ),
                  ),
                  LessonKey(
                    tone: KeyTone.accent,
                    icon: Icons.mail_outline_rounded,
                    label: 'Send',
                    onPressed:
                        lesson.from == lesson.to ||
                            _trip.isAnimating ||
                            busy ||
                            desk.busy
                        ? null
                        : _send,
                  ),
                ],
              )
            : desk.busy
            ? null
            : LessonKey(
                tone: KeyTone.accent,
                label: 'Label machines',
                onPressed: busy ? null : lesson.askToRead,
              );
        if (wide) {
          return Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Wrap(
                spacing: 14,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(width: (ready ? 312 : 240) * scale, child: tools),
                  history,
                ],
              ),
              ?action,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            tools,
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: [history, ?action],
            ),
          ],
        );
      },
    );
  }

  Widget _travel(BuildContext context) {
    final machines = lesson.machines;
    final from = lesson.from!, to = lesson.to!;
    Widget pick(String label, String value, ValueChanged<String> choose) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _line(context, label),
        const SizedBox(width: 8),
        Flexible(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.textScalerOf(context).scale(150),
            ),
            child: DropdownButton<String>(
              isExpanded: true,
              value: value,
              onChanged: (id) => choose(id!),
              items: [
                for (final machine in machines.values)
                  DropdownMenuItem(
                    value: machine.id,
                    child: Text(machine.name),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
    final joined = lesson.links.any(
      (link) =>
          link.ends == (from: from, to: to) ||
          link.ends == (from: to, to: from),
    );
    return Wrap(
      spacing: 14,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        pick('From', from, (id) => lesson.travel(from: id)),
        pick('to', to, (id) => lesson.travel(to: id)),
        if (from != to && !joined)
          TextButton(
            onPressed: () => lesson.join(from, to),
            child: const Text('Join'),
          ),
      ],
    );
  }

  Widget _editor(BuildContext context, Machine machine) => Wrap(
    spacing: 10,
    runSpacing: 8,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      SizedBox(
        width: 200,
        child: Semantics(
          label: 'Name of this machine',
          child: TextField(
            controller: _name,
            onSubmitted: (name) => lesson.rename(machine, name),
          ),
        ),
      ),
      LessonKey(
        icon: Icons.check_rounded,
        tooltip: 'Rename',
        onPressed: () => lesson.rename(machine, _name.text),
      ),
      LessonKey(
        icon: Icons.delete_outline_rounded,
        tooltip: 'Remove this machine',
        onPressed: () => lesson.removeMachine(machine),
      ),
    ],
  );

  Widget _linkEditor(BuildContext context, Link link) => Wrap(
    spacing: 10,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      _line(context, _linkName(link)),
      LessonKey(
        icon: Icons.delete_outline_rounded,
        tooltip: 'Remove this line',
        onPressed: () => lesson.removeLink(link),
      ),
    ],
  );

  /// Everything on the sheet in words, for the keyboard and screen readers.
  Widget _lines(BuildContext context) {
    final machines = lesson.machines;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final machine in machines.values)
          ActionChip(
            label: Text(machine.name),
            tooltip: 'Rename or remove ${machine.name}',
            onPressed: () => _select(machine.id),
          ),
        for (final link in lesson.links)
          InputChip(
            label: Text(_linkName(link)),
            selected: _selected == link.id,
            showCheckmark: false,
            onPressed: () => _select(link.id),
          ),
      ],
    );
  }

  Widget _line(BuildContext context, String words) => Text(
    words,
    style: TextStyle(fontSize: 16, height: 1.4, color: Study.of(context).ink),
  );
}
