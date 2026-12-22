import 'package:material_ui/material_ui.dart';

import 'memory.dart';
import 'observatory.dart';
import 'study.dart';

/// A sheet of note paper with its lower corner folded over. The back of the
/// paper, in [back], shows on the fold.
class FoldedNote extends StatelessWidget {
  const FoldedNote({super.key, required this.back, required this.child});
  final Color back;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _NotePainter(Study.of(context), back),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 8, 24),
      child: child,
    ),
  );
}

class _NotePainter extends CustomPainter {
  const _NotePainter(this.study, this.back);
  final Study study;
  final Color back;

  @override
  void paint(Canvas canvas, Size size) {
    const round = Radius.circular(16);
    const fold = 26.0;
    final w = size.width, h = size.height - 4;
    final sheet = Path()
      ..moveTo(16, 0)
      ..lineTo(w - 16, 0)
      ..arcToPoint(Offset(w, 16), radius: round)
      ..lineTo(w, h - fold)
      ..lineTo(w - fold, h)
      ..lineTo(16, h)
      ..arcToPoint(Offset(0, h - 16), radius: round)
      ..lineTo(0, 16)
      ..arcToPoint(const Offset(16, 0), radius: round)
      ..close();
    final edge = Color.lerp(study.line, study.ink, study.dark ? .12 : .16)!;
    final corner = Path()
      ..moveTo(w, h - fold)
      ..lineTo(w - fold + 7, h - fold)
      ..quadraticBezierTo(w - fold, h - fold, w - fold, h - fold + 7)
      ..lineTo(w - fold, h)
      ..close();
    canvas
      ..drawPath(sheet.shift(const Offset(0, 4)), Paint()..color = edge)
      ..drawPath(sheet, Paint()..color = study.sheet)
      ..drawPath(
        sheet,
        Paint()
          ..color = edge
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3,
      )
      ..drawPath(corner, Paint()..color = back);
  }

  @override
  bool shouldRepaint(_NotePainter old) =>
      old.study.dark != study.dark || old.back != back;
}

/// A deleted note that folds up into a bird and flies off, after which the
/// notes below it close the gap.
class NoteDeparture extends StatelessWidget {
  const NoteDeparture({super.key, required this.done, required this.child});
  final VoidCallback done;
  final Widget child;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 900),
        onEnd: done,
        child: child,
        builder: (context, at, child) {
          final fold = Curves.easeInCubic.transform((at / .35).clamp(0, 1));
          final fly = Curves.easeInQuad.transform(
            ((at - .25) / .75).clamp(0, 1),
          );
          final close = Curves.easeInOut.transform(
            ((at - .45) / .55).clamp(0, 1),
          );
          return Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              ClipRect(
                child: Align(
                  heightFactor: 1 - close,
                  child: Opacity(
                    opacity: 1 - fold,
                    child: Transform.scale(scale: 1 - fold * .7, child: child),
                  ),
                ),
              ),
              Positioned.fill(
                child: OverflowBox(
                  maxHeight: double.infinity,
                  child: Transform.translate(
                    offset: Offset(260 * fly, -320 * fly),
                    child: Opacity(
                      opacity: fold * (1 - fly),
                      child: const FoldedBird(size: 58),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

/// The exam date as the page of a desk calendar. Pressing it changes the date.
class CalendarLeaf extends StatelessWidget {
  const CalendarLeaf({
    super.key,
    required this.date,
    required this.today,
    required this.onPressed,
  });

  /// The stored date, which may not be a real day.
  final String? date;
  final DateTime today;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final s = Study.of(context);
    final words = MaterialLocalizations.of(context);
    final day = date == null ? null : calendarDay(date!);
    final (top, middle, bottom, spoken) = switch ((date, day)) {
      (null, _) => ('Exam date', null, 'Add a date', 'Add an exam date'),
      (final raw?, null) => (
        'Exam date',
        null,
        '$raw is not a real date',
        'Exam date $raw is not a real date. Change it',
      ),
      (_, final day?) => (
        words.formatMonthYear(day),
        '${day.day}',
        _away(daysBetween(today, day)),
        'Exam on ${words.formatFullDate(day)}, ${_away(daysBetween(today, day))}. Change exam date',
      ),
    };
    final edge = Color.lerp(s.line, s.ink, s.dark ? .12 : .16)!;
    const print = Color(0xff302139);
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: spoken,
      onTap: onPressed,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            boxShadow: [BoxShadow(color: edge, offset: const Offset(0, 5))],
          ),
          child: Material(
            color: s.paper,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: edge, width: 1.3),
            ),
            child: InkWell(
              onTap: onPressed,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 148),
                child: IntrinsicWidth(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ColoredBox(
                        color: s.gold,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 7, 14, 8),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceAround,
                                children: [
                                  for (var i = 0; i < 2; i++)
                                    Container(
                                      width: 9,
                                      height: 9,
                                      decoration: BoxDecoration(
                                        color: s.paper,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: print,
                                          width: 1.5,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                top,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: print,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                        child: Column(
                          children: [
                            if (middle == null)
                              Icon(
                                Icons.edit_calendar_rounded,
                                size: 34,
                                color: s.accent,
                              )
                            else
                              Text(middle, style: s.title(50)),
                            const SizedBox(height: 2),
                            Text(
                              bottom,
                              textAlign: TextAlign.center,
                              style: TextStyle(color: s.ink, fontSize: 15),
                            ),
                          ],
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
    );
  }

  static String _away(int days) => switch (days) {
    0 => 'today',
    1 => 'tomorrow',
    -1 => 'yesterday',
    < 0 => '${-days} days ago',
    _ => 'in $days days',
  };
}
