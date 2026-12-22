import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'lesson_ink.dart';
import 'lesson_key.dart';
import 'question_answer.dart';
import 'study.dart';

/// A typed number. [text] is how the learner wrote it, without its unit.
typedef _Number = ({
  String text,
  double value,
  int decimals,
  bool comma,
  bool fraction,
});

final _grouped = RegExp(r'^\d{1,3}(?:[,   ]\d{3})+(?:\.\d+)?$');
final _plain = RegExp(r'^(?:\d+(?:[.,]\d*)?|[.,]\d+)$');
final _fraction = RegExp(r'^(\d+)\s*/\s*(\d+)$');

/// Reads a line that is a number and nothing else but its [unit]. A number in
/// another unit is not read, so the panel never shows it as this one.
_Number? _readNumber(String line, String? unit) {
  var text = line.trim();
  if (unit != null) {
    final low = text.toLowerCase(), mark = unit.toLowerCase();
    if (low.length == text.length && mark.length == unit.length) {
      if (low.endsWith(mark)) {
        text = text.substring(0, text.length - mark.length).trim();
      } else if (low.startsWith(mark)) {
        text = text.substring(mark.length).trim();
      }
    }
  }
  final sign = text.startsWith(RegExp('[-−]')) ? -1.0 : 1.0;
  final body = text.replaceFirst(RegExp(r'^[-−+]\s*'), '');
  // Doubles hold fifteen digits exactly.
  if (RegExp(r'\d').allMatches(body).length > 15) return null;
  if (_fraction.firstMatch(body) case final parts?) {
    final under = int.parse(parts[2]!);
    return under == 0
        ? null
        : (
            text: text,
            value: sign * int.parse(parts[1]!) / under,
            decimals: 2,
            comma: false,
            fraction: true,
          );
  }
  final String digits;
  final grouped = _grouped.hasMatch(body);
  if (grouped) {
    digits = body.replaceAll(RegExp(r'[,   ]'), '');
  } else if (_plain.hasMatch(body)) {
    digits = body.replaceFirst(',', '.');
  } else {
    return null;
  }
  final point = digits.indexOf('.');
  return (
    text: text,
    value:
        sign * double.parse('0${digits.endsWith('.') ? '${digits}0' : digits}'),
    decimals: point < 0 ? 0 : digits.length - point - 1,
    comma: !grouped && body.contains(','),
    fraction: false,
  );
}

String _write(double value, int decimals, {required bool comma}) {
  final text = value.toStringAsFixed(decimals);
  return comma ? text.replaceFirst('.', ',') : text;
}

/// The number in the draft on a tape measure. The learner types it in the
/// composer, or moves it by one of its last digit with the keys.
class QuestionNumber extends StatefulWidget {
  const QuestionNumber({
    super.key,
    required this.unit,
    required this.draft,
    required this.enabled,
    required this.edit,
  });
  final String? unit;
  final TextEditingController draft;
  final bool enabled;
  final VoidCallback? edit;

  @override
  State<QuestionNumber> createState() => _QuestionNumberState();
}

class _QuestionNumberState extends State<QuestionNumber> {
  late final slot = AnswerSlot(
    widget.draft,
    (line) => _readNumber(line, widget.unit) != null,
  );

  String _withUnit(String number) => switch (widget.unit) {
    null => number,
    final unit when unit.startsWith(RegExp('[%‰°]')) => '$number$unit',
    final unit => '$number $unit',
  };

  /// The answer one step [way] (1 or -1) from [from], or null when a step
  /// means nothing there.
  String? _next(_Number? from, int way) {
    if (from == null) return _withUnit('$way');
    if (from.fraction) return null;
    final scale = math.pow(10, from.decimals);
    final next = ((from.value * scale).round() + way) / scale;
    final text = _withUnit(_write(next, from.decimals, comma: from.comma));
    return _readNumber(text, widget.unit) == null ? null : text;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.draft,
    builder: (context, _) {
      final answer = slot.answer;
      final number = answer == null ? null : _readNumber(answer, widget.unit);
      final more = widget.enabled ? _next(number, 1) : null;
      final less = widget.enabled ? _next(number, -1) : null;
      final edit = widget.enabled ? widget.edit : null;
      VoidCallback? put(String? next) =>
          next == null ? null : () => slot.put(next);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            container: true,
            label: 'Number in your answer',
            value: number == null ? 'None' : _withUnit(number.text),
            increasedValue: more,
            decreasedValue: less,
            onIncrease: put(more),
            onDecrease: put(less),
            onTap: edit,
            child: ExcludeSemantics(
              child: MouseRegion(
                cursor: edit == null
                    ? MouseCursor.defer
                    : SystemMouseCursors.text,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: edit,
                  child: _figure(context, number),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            spacing: 10,
            children: [
              LessonKey(
                onPressed: put(less),
                icon: Icons.remove_rounded,
                tooltip: 'Lower the number',
              ),
              Expanded(child: _Tape(number)),
              LessonKey(
                onPressed: put(more),
                icon: Icons.add_rounded,
                tooltip: 'Raise the number',
              ),
            ],
          ),
        ],
      );
    },
  );

  /// The number as written, or an open line to fill.
  Widget _figure(BuildContext context, _Number? number) {
    final study = Study.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final base = DefaultTextStyle.of(context).style;
    final written = Text(
      number?.text ?? ' ',
      style: base.copyWith(
        fontFamily: Study.hand,
        fontSize: 40,
        height: 1.2,
        color: study.accent,
      ),
    );
    return SizedBox(
      height: scaler.scale(40) * 1.35,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          spacing: 10,
          children: [
            if (number != null)
              written
            else
              // The empty text keeps the line on the baseline of the unit.
              Stack(
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 96),
                    child: written,
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: scaler.scale(8),
                    height: 8,
                    child: PenStroke(color: study.muted, width: 2.2),
                  ),
                ],
              ),
            if (widget.unit case final unit?)
              Text(
                unit,
                style: base.copyWith(
                  fontSize: 21,
                  height: 1.2,
                  color: study.muted,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Tape extends StatelessWidget {
  const _Tape(this.number);
  final _Number? number;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.6);
    return ExcludeSemantics(
      child: SizedBox(
        height: 54 + scaler.scale(14),
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: number?.value ?? 0),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
          builder: (context, value, _) => CustomPaint(
            painter: _TapePainter(
              study: Study.of(context),
              scaler: scaler,
              value: value,
              decimals: number?.decimals ?? 0,
              comma: number?.comma ?? false,
              read: number != null,
            ),
          ),
        ),
      ),
    );
  }
}

/// A tape measure pulled along under a fixed pointer. One tick is one of the
/// last digit of the number.
class _TapePainter extends CustomPainter {
  const _TapePainter({
    required this.study,
    required this.scaler,
    required this.value,
    required this.decimals,
    required this.comma,
    required this.read,
  });
  final Study study;
  final TextScaler scaler;
  final double value;
  final int decimals;
  final bool comma, read;

  static const _apart = 11.0, _print = Color(0xff302139);

  TextPainter _label(double at) => TextPainter(
    text: TextSpan(
      text: _write(at == 0 ? 0 : at, math.max(0, decimals - 1), comma: comma),
      style: const TextStyle(
        fontFamily: Study.reading,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: _print,
      ),
    ),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.width / 2;
    final band = RRect.fromLTRBR(
      0,
      12,
      size.width,
      size.height - 4,
      const Radius.circular(8),
    );
    final edge = Color.lerp(study.gold, _print, .45)!;
    canvas
      ..drawRRect(band.shift(const Offset(0, 4)), Paint()..color = edge)
      ..drawRRect(band, Paint()..color = study.gold)
      ..save()
      ..clipRRect(band);
    final scale = math.pow(10, decimals).toDouble();
    final here = value * scale;
    final reach = (middle / _apart).ceil() + 1;
    final widest = _label(here.abs() < 10 ? -10 / scale : value).width + 14;
    final every = [
      10,
      20,
      50,
      100,
    ].firstWhere((n) => n * _apart > widest, orElse: () => 100);
    final pen = Paint()
      ..color = _print
      ..strokeCap = StrokeCap.round;
    final from = here.round();
    // Labels reach further than their tick, so look for them past the edge.
    for (var tick = from - reach - 8; tick <= from + reach + 8; tick++) {
      final x = middle + (tick - here) * _apart;
      final labelled = tick % every == 0;
      canvas.drawLine(
        Offset(x, band.top + 1),
        Offset(
          x,
          band.top +
              (labelled
                  ? 21
                  : tick % 5 == 0
                  ? 16
                  : 10),
        ),
        pen..strokeWidth = labelled ? 2.2 : 1.4,
      );
      if (labelled) {
        final label = _label(tick / scale);
        label.paint(canvas, Offset(x - label.width / 2, band.top + 24));
        label.dispose();
      }
    }
    canvas
      ..restore()
      ..drawRRect(
        band.deflate(.7),
        Paint()
          ..color = edge
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
    if (!read) return;
    final pointer = Path()
      ..moveTo(middle - 9, 1)
      ..lineTo(middle + 9, 1)
      ..lineTo(middle + 1.4, 17)
      ..lineTo(middle + 1.4, 36)
      ..lineTo(middle - 1.4, 36)
      ..lineTo(middle - 1.4, 17)
      ..close();
    canvas
      ..drawPath(
        pointer,
        Paint()
          ..color = study.sheet
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeJoin = StrokeJoin.round,
      )
      ..drawPath(pointer, Paint()..color = study.accent);
  }

  @override
  bool shouldRepaint(_TapePainter old) =>
      old.study.dark != study.dark ||
      old.scaler != scaler ||
      old.value != value ||
      old.decimals != decimals ||
      old.comma != comma ||
      old.read != read;
}
