import 'package:material_ui/material_ui.dart';

import 'home_palette.dart';
import 'memory.dart';
import 'observatory.dart';
import 'study.dart';

/// The surface every part of the Memory screen lies on, close to the sky.
BoxDecoration memoryPanel(Study s) => BoxDecoration(
  color: s.panel,
  borderRadius: BorderRadius.circular(24),
  border: Border.all(color: s.rim),
  boxShadow: [
    BoxShadow(
      color: Colors.black.withValues(alpha: s.dark ? .18 : .08),
      blurRadius: 26,
      offset: const Offset(0, 8),
    ),
  ],
);

/// Lets a part grow or shrink in place when its editor opens or closes.
class Unfolding extends StatelessWidget {
  const Unfolding({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery.disableAnimationsOf(context)
      ? child
      : AnimatedSize(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          clipBehavior: Clip.none,
          child: child,
        );
}

/// A sheet of note paper with its lower corner folded over. The back of the
/// paper, in [back], shows on the fold. The corner lifts under the pointer or
/// while something on the note has keyboard focus.
class FoldedNote extends StatefulWidget {
  const FoldedNote({super.key, required this.back, required this.child});
  final Color back;
  final Widget child;

  @override
  State<FoldedNote> createState() => _FoldedNoteState();
}

class _FoldedNoteState extends State<FoldedNote> {
  bool hovered = false, focused = false;

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onFocusChange: (value) => setState(() => focused = value),
    child: MouseRegion(
      onEnter: (_) => setState(() => hovered = true),
      onExit: (_) => setState(() => hovered = false),
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: hovered || focused ? 1 : 0),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 8, 24),
          child: widget.child,
        ),
        builder: (context, lift, child) => CustomPaint(
          painter: _NotePainter(Study.of(context), widget.back, lift),
          child: child,
        ),
      ),
    ),
  );
}

class _NotePainter extends CustomPainter {
  const _NotePainter(this.study, this.back, this.lift);
  final Study study;
  final Color back;
  final double lift;

  @override
  void paint(Canvas canvas, Size size) {
    const round = Radius.circular(20);
    final fold = 24 + 11 * lift;
    final w = size.width, h = size.height;
    final sheet = Path()
      ..moveTo(20, 0)
      ..lineTo(w - 20, 0)
      ..arcToPoint(Offset(w, 20), radius: round)
      ..lineTo(w, h - fold)
      ..lineTo(w - fold, h)
      ..lineTo(20, h)
      ..arcToPoint(Offset(0, h - 20), radius: round)
      ..lineTo(0, 20)
      ..arcToPoint(const Offset(20, 0), radius: round)
      ..close();
    final corner = Path()
      ..moveTo(w, h - fold)
      ..lineTo(w - fold + 8, h - fold)
      ..quadraticBezierTo(w - fold, h - fold, w - fold, h - fold + 8)
      ..lineTo(w - fold, h)
      ..close();
    canvas
      ..drawPath(
        sheet.shift(Offset(0, 5 + 2 * lift)),
        Paint()
          ..color = Colors.black.withValues(alpha: study.dark ? .2 : .09)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      )
      ..drawPath(sheet, Paint()..color = study.panel)
      ..drawPath(
        sheet,
        Paint()
          ..color = Color.lerp(study.rim, study.lavender, .6 * lift)!
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      )
      ..drawPath(corner, Paint()..color = back);
  }

  @override
  bool shouldRepaint(_NotePainter old) =>
      old.study.dark != study.dark || old.back != back || old.lift != lift;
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
            boxShadow: [BoxShadow(color: s.rim, offset: const Offset(0, 5))],
          ),
          child: Material(
            color: s.panel,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: s.rim, width: 1.3),
            ),
            child: InkWell(
              hoverColor: s.lavender.withValues(alpha: .12),
              focusColor: s.lavender.withValues(alpha: .26),
              onTap: onPressed,
              child: ConstrainedBox(
                // Narrow enough on a phone to sit beside the goal's button.
                constraints: BoxConstraints(
                  minWidth: MediaQuery.sizeOf(context).width < 480 ? 126 : 148,
                ),
                child: IntrinsicWidth(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ColoredBox(
                        color: s.action,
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
                                        color: s.panel,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: s.onAction,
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
                                style: TextStyle(
                                  color: s.onAction,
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
                                color: s.lavender,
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
