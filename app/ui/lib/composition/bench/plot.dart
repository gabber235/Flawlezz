import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../study.dart';
import 'circuit.dart';
import 'craft.dart';
import 'mat.dart' show ampsText;

/// A sheet of graph paper. The learner sketches a prediction on it and the
/// measurements land on top.
class PlotSheet extends StatefulWidget {
  const PlotSheet({
    super.key,
    required this.runs,
    required this.now,
    required this.marks,
    required this.onStart,
    required this.onSketch,
    required this.onEnd,
    required this.onEdit,
    required this.onClear,
    this.readOnly = false,
  });

  /// Measurements grouped by wiring, latest last.
  final List<List<List<num>>> runs;

  /// The present point, or null while there is no reading.
  final List<num>? now;
  final Map<int, double> marks;

  /// Asks to begin a stroke. False when the bench is held elsewhere.
  final bool Function() onStart;
  final ValueChanged<Map<int, double>> onSketch;
  final void Function({required bool cancel}) onEnd;

  /// One complete change, applied to the latest marks rather than to [marks],
  /// because keys can repeat faster than frames.
  final void Function(void Function(Map<int, double> marks) change) onEdit;
  final VoidCallback? onClear;

  /// Shows the sheet without a way to draw on it. Touches scroll the page.
  final bool readOnly;

  @override
  State<PlotSheet> createState() => _PlotSheetState();
}

class _PlotSheetState extends State<PlotSheet> {
  final area = GlobalKey();
  Map<int, double> stroke = {};
  Offset? last;
  int column = 5;
  bool focused = false;

  /// The place under [position] in ohms and amperes.
  Offset _value(Offset position) {
    final box = area.currentContext!.findRenderObject()! as RenderBox;
    final frame = _PlotPainter.frame(box.size);
    final at = box.globalToLocal(position);
    return Offset(
      (minOhms + (at.dx - frame.left) / frame.width * (maxOhms - minOhms))
          .clamp(minOhms, maxOhms),
      ((frame.bottom - at.dy) / frame.height * sheetAmps).clamp(0, sheetAmps),
    );
  }

  double _tidy(double amps) => (amps * 20).round() / 20;

  bool _down(Offset position) {
    if (!widget.onStart()) return false;
    final at = _value(position);
    stroke = {...widget.marks, at.dx.round(): _tidy(at.dy)};
    last = at;
    widget.onSketch(stroke);
    return true;
  }

  void _move(Offset position) {
    final from = last!, to = _value(position);
    final left = math.min(from.dx, to.dx), right = math.max(from.dx, to.dx);
    // A quick stroke passes several columns between two events.
    // Ending a stroke just short of a column still means that column.
    for (var ohms = (left - .3).ceil(); ohms <= (right + .3).floor(); ohms++) {
      final t = right == left
          ? 1.0
          : ((ohms - from.dx) / (to.dx - from.dx)).clamp(0.0, 1.0);
      stroke[ohms] = _tidy(from.dy + (to.dy - from.dy) * t);
    }
    last = to;
    widget.onSketch({...stroke});
  }

  void _step(double by) => widget.onEdit((marks) {
    final old = marks[column];
    marks[column] = _tidy(old == null ? 2 : (old + by).clamp(0, sheetAmps));
  });

  void _across(int by) => setState(
    () => column = (column + by).clamp(minOhms.toInt(), maxOhms.toInt()),
  );

  KeyEventResult _key(FocusNode _, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowLeft:
        _across(-1);
      case LogicalKeyboardKey.arrowRight:
        _across(1);
      case LogicalKeyboardKey.arrowUp:
        _step(.25);
      case LogicalKeyboardKey.arrowDown:
        _step(-.25);
      case LogicalKeyboardKey.delete || LogicalKeyboardKey.backspace:
        widget.onEdit((marks) => marks.remove(column));
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  String get _summary => [
    for (final mark in widget.marks.entries)
      '${ampsText(mark.value)} amperes sketched at ${mark.key} ohms',
    for (final point in widget.runs.last)
      '${ampsText(point[1])} amperes measured at ${point[0]} ohms',
  ].join(', ');

  String get _described {
    final mark = widget.marks[column];
    return [
      'At $column ohms, ',
      mark == null ? 'nothing sketched' : '${ampsText(mark)} amperes sketched',
      for (final point in widget.runs.last)
        if ((point[0] - column).abs() < .05)
          ', ${ampsText(point[1])} amperes measured',
    ].join();
  }

  @override
  Widget build(BuildContext context) {
    final craft = Craft.of(context);
    final words = TextStyle(
      fontFamily: Study.reading,
      fontSize: 15,
      height: 1.25,
      color: Craft.ink,
    );
    final otherWiring = widget.runs.where((run) => run.isNotEmpty).length > 1;
    return CustomPaint(
      painter: _SheetPainter(craft),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 26, 16, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.readOnly
                  ? 'Current against resistance'
                  : 'Sketch your prediction',
              style: Study.of(context).title(20).copyWith(color: Craft.ink),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 230),
                child: _paper(context),
              ),
            ),
            Wrap(
              spacing: 14,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (!widget.readOnly || widget.marks.isNotEmpty)
                  _Key('Your sketch', Craft.pencil, words),
                _Key('Measured', Craft.coralDeep, words),
                if (otherWiring)
                  _Key('Other wiring', const Color(0xffa0817f), words),
                if (!widget.readOnly)
                  TextButton(
                    onPressed: widget.onClear,
                    style: TextButton.styleFrom(
                      foregroundColor: Craft.pencil,
                      disabledForegroundColor: Craft.inkSoft.withValues(
                        alpha: .6,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    child: const Text('Clear sketch'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _paper(BuildContext context) {
    final drawing = CustomPaint(
      key: area,
      size: Size.infinite,
      painter: _PlotPainter(
        widget.runs,
        widget.now,
        widget.marks,
        focused && !widget.readOnly ? column : null,
        MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
      ),
    );
    const label = 'Graph of current in amperes against dial resistance';
    if (widget.readOnly) {
      return Semantics(
        container: true,
        image: true,
        label: label,
        value: _summary,
        child: drawing,
      );
    }
    return Focus(
      onKeyEvent: _key,
      onFocusChange: (now) => setState(() => focused = now),
      child: Builder(
        builder: (context) => Semantics(
          container: true,
          slider: true,
          focusable: true,
          focused: focused,
          label: label,
          value: _described,
          increasedValue: 'More current',
          decreasedValue: 'Less current',
          onIncrease: () => _step(.25),
          onDecrease: () => _step(-.25),
          customSemanticsActions: {
            const CustomSemanticsAction(label: 'Next resistance'): () =>
                _across(1),
            const CustomSemanticsAction(label: 'Previous resistance'): () =>
                _across(-1),
          },
          child: Grab(
            cursor: SystemMouseCursors.precise,
            onDown: (at) {
              Focus.of(context).requestFocus();
              return _down(at);
            },
            onMove: _move,
            onUp: () => widget.onEnd(cancel: false),
            onCancel: () => widget.onEnd(cancel: true),
            child: drawing,
          ),
        ),
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key(this.label, this.color, this.style);
  final String label;
  final Color color;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 16,
        height: 4,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      const SizedBox(width: 6),
      Flexible(child: Text(label, style: style)),
    ],
  );
}

class _SheetPainter extends CustomPainter {
  const _SheetPainter(this.craft);
  final Craft craft;

  @override
  void paint(Canvas canvas, Size size) {
    const corner = 26.0;
    final paper = Path()
      ..addPolygon([
        const Offset(2, 8),
        Offset(size.width - 1, 6),
        Offset(size.width - 2, size.height - corner),
        Offset(size.width - corner, size.height - 2),
        Offset(1, size.height - 1),
      ], true);
    canvas.drawPath(
      paper.shift(const Offset(0, 6)),
      Paint()
        ..color = craft.shadow
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    canvas.drawPath(paper, Paint()..color = craft.sheet);
    fold(canvas, craft.sheetFold, [
      Offset(size.width - 2, size.height - corner),
      Offset(size.width - corner, size.height - 2),
      Offset(size.width - corner + 3, size.height - corner + 3),
    ]);
    // Tape holds the sheet to the desk.
    canvas.save();
    canvas.translate(size.width / 2, 9);
    canvas.rotate(-.03);
    fold(canvas, const Color(0xdd9fded0), const [
      Offset(-46, -9),
      Offset(46, -9),
      Offset(43, -3),
      Offset(46, 3),
      Offset(43, 9),
      Offset(-46, 9),
      Offset(-43, 3),
      Offset(-46, -3),
    ]);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SheetPainter old) => old.craft.dark != craft.dark;
}

class _PlotPainter extends CustomPainter {
  const _PlotPainter(this.runs, this.now, this.marks, this.column, this.scaler);
  final List<List<List<num>>> runs;
  final List<num>? now;
  final Map<int, double> marks;
  final int? column;
  final TextScaler scaler;

  static Rect frame(Size size) =>
      Rect.fromLTRB(30, 26, size.width - 12, size.height - 44);

  @override
  void paint(Canvas canvas, Size size) {
    final frame = _PlotPainter.frame(size);
    Offset at(num ohms, num amps) => Offset(
      frame.left + (ohms - minOhms) / (maxOhms - minOhms) * frame.width,
      frame.bottom - amps.clamp(0, sheetAmps) / sheetAmps * frame.height,
    );
    void words(String text, Offset place, {double size = 14}) => letter(
      canvas,
      text,
      place,
      size: size,
      color: Craft.inkSoft,
      weight: FontWeight.w500,
      scaler: scaler,
    );

    final line = Paint()..color = const Color(0x2c4d3a78);
    final axis = Paint()
      ..color = Craft.inkSoft
      ..strokeWidth = 1.6;
    for (var ohms = 1; ohms <= 10; ohms++) {
      final x = at(ohms, 0).dx;
      canvas.drawLine(Offset(x, frame.top), Offset(x, frame.bottom), line);
      if (ohms % 3 == 1) words('$ohms', Offset(x, frame.bottom + 13));
    }
    for (var amps = 0; amps <= sheetAmps; amps++) {
      final y = at(1, amps).dy;
      canvas.drawLine(Offset(frame.left, y), Offset(frame.right, y), line);
      if (amps.isEven) words('$amps', Offset(frame.left - 14, y));
    }
    canvas
      ..drawLine(frame.bottomLeft, frame.bottomRight, axis)
      ..drawLine(frame.topLeft, frame.bottomLeft, axis);
    words('Current (A)', Offset(frame.left + 28, 9));
    words('Dial (Ω)', Offset(frame.center.dx, frame.bottom + 32));

    if (column case final column?) {
      canvas.drawLine(
        at(column, 0),
        at(column, sheetAmps),
        Paint()
          ..color = Craft.pencil.withValues(alpha: .5)
          ..strokeWidth = 3,
      );
    }

    for (final (i, run) in runs.indexed) {
      final latest = i == runs.length - 1;
      final color = latest ? Craft.coralDeep : const Color(0x99a0817f);
      final pen = Paint()
        ..color = color
        ..strokeWidth = latest ? 3 : 2
        ..strokeCap = StrokeCap.round;
      for (final (j, point) in run.indexed) {
        final here = at(point[0], point[1]);
        // Only measurements that lie close together are joined.
        if (j > 0 && point[0] - run[j - 1][0] <= .8) {
          canvas.drawLine(at(run[j - 1][0], run[j - 1][1]), here, pen);
        }
        canvas.drawCircle(here, latest ? 2.8 : 2, Paint()..color = color);
      }
    }

    final pencil = Paint()
      ..color = Craft.pencil
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (final MapEntry(key: ohms, value: amps) in marks.entries) {
      final here = at(ohms, amps);
      if (marks[ohms + 1] case final next?) {
        final there = at(ohms + 1, next);
        // Two passes that miss each other slightly, as a pencil does.
        canvas
          ..drawLine(here, there, pencil)
          ..drawLine(
            here + const Offset(1, 1.5),
            there + const Offset(-1, -1),
            Paint()
              ..color = Craft.pencil.withValues(alpha: .4)
              ..strokeWidth = 1.5,
          );
      }
      canvas.drawCircle(here, 3.4, Paint()..color = Craft.pencil);
    }

    if (now case final now?) {
      final here = at(now[0], now[1]);
      final outside = now[1] > sheetAmps
          ? -1
          : now[1] < 0
          ? 1
          : 0;
      if (outside == 0) {
        canvas
          ..drawCircle(here, 8, Paint()..color = Craft.cream)
          ..drawCircle(
            here,
            8,
            Paint()
              ..color = Craft.coralDeep
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3.4,
          );
      } else {
        fold(canvas, Craft.coralDeep, [
          here + Offset(0, 11.0 * outside),
          here + Offset(-8, -3.0 * outside),
          here + Offset(8, -3.0 * outside),
        ]);
        words(
          'Off the sheet',
          Offset(
            here.dx.clamp(frame.left + 48, frame.right - 48),
            here.dy - 22.0 * outside,
          ),
        );
      }
    } else {
      words('No reading to plot', Offset(frame.center.dx, frame.top + 16));
    }
  }

  // Lists arrive rebuilt, and painting them is cheaper than comparing them.
  @override
  bool shouldRepaint(_PlotPainter old) => true;
}
