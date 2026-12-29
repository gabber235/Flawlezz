part of 'connection.dart';

/// The learner still chooses when to start a billable conversation.
class _Welcome extends StatelessWidget {
  const _Welcome({
    required this.provider,
    required this.data,
    required this.busy,
    required this.error,
    required this.open,
    required this.settings,
  });

  final String provider;
  final Connections data;
  final bool busy;
  final String? error;
  final VoidCallback open, settings;

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    final trial = provider == 'trial' ? data.trial : null;
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final still = MediaQuery.disableAnimationsOf(context);
    final remaining = trial == null
        ? null
        : (trial.budget - trial.spent).toStringAsFixed(2);
    final detail = trial == null
        ? '${Provider.values.byName(provider).label} key saved •••• ${data.keys[Provider.values.byName(provider)]}'
        : trial.renews
        ? '\$$remaining left this week. ${trial.refill(context)}. Unused credit expires.'
        : '\$$remaining in study credit until ${MaterialLocalizations.of(context).formatMediumDate(trial.endsAt)}.';
    final quiet = wide ? Color.lerp(study.ink, _wall(study), .17) : study.muted;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: still ? 1 : 0, end: 1),
        duration: still ? Duration.zero : const Duration(milliseconds: 1520),
        builder: (context, time, _) {
          Widget enter(double start, Widget child) {
            final progress = Interval(
              start,
              start + .24,
              curve: Curves.easeOutCubic,
            ).transform(time);
            return Opacity(
              opacity: progress,
              child: Transform.translate(
                offset: Offset(0, 25 * (1 - progress)),
                child: child,
              ),
            );
          }

          final interactive = time >= .74;
          return Padding(
            padding: EdgeInsets.symmetric(vertical: wide ? 60 : 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                enter(
                  .3,
                  Row(
                    children: [
                      Icon(
                        Icons.check_circle_rounded,
                        color: study.accent,
                        size: 23,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          trial?.label ?? paymentLabel(provider),
                          style: TextStyle(
                            color: study.accent,
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                enter(
                  .36,
                  Semantics(
                    liveRegion: true,
                    header: true,
                    child: Text(
                      trial == null ? 'Key saved' : 'You’re in!',
                      style: study.title(wide ? 68 : 46),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                enter(
                  .4,
                  Text(
                    detail,
                    style: TextStyle(
                      color: study.ink,
                      fontSize: wide ? 21 : 18,
                    ),
                  ),
                ),
                SizedBox(height: wide ? 32 : 20),
                for (final (index, line) in const [
                  'Explore a question with your tutor.',
                  'Turn your notes into a lesson.',
                  'Practice what you’re starting to forget.',
                ].indexed)
                  enter(
                    .46 + index * .07,
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Transform.scale(
                            scale: Interval(
                              .46 + index * .07,
                              .72 + index * .07,
                              curve: Curves.easeOutBack,
                            ).transform(time),
                            child: CustomPaint(
                              size: const Size.square(42),
                              painter: _StudyIcon(index),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              line,
                              style: TextStyle(
                                fontSize: wide ? 19 : 17,
                                height: 1.3,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                SizedBox(height: wide ? 30 : 18),
                if (error case final message?) ...[
                  _Notice(study, message, live: true),
                  const SizedBox(height: 12),
                ],
                enter(
                  .69,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FilledButton(
                        onPressed: busy || !interactive ? null : open,
                        style: FilledButton.styleFrom(
                          disabledBackgroundColor: study.accent,
                          disabledForegroundColor: study.onAccent,
                          backgroundColor: study.accent,
                          foregroundColor: study.onAccent,
                          minimumSize: const Size(64, 58),
                        ),
                        child: busy
                            ? SizedBox.square(
                                dimension: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: study.onAccent,
                                ),
                              )
                            : const Wrap(
                                alignment: WrapAlignment.center,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 12,
                                children: [
                                  Text('Meet your tutor'),
                                  Icon(Icons.arrow_forward_rounded),
                                ],
                              ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        trial == null
                            ? '${Provider.values.byName(provider).label} will check your key and charge for the first reply.'
                            : trial.renews
                            ? 'Your tutor’s first greeting uses this week’s credit.'
                            : 'Your tutor’s first greeting uses trial credit.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: quiet, fontSize: 15),
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: TextButton(
                          style: TextButton.styleFrom(
                            disabledForegroundColor: study.ink,
                            foregroundColor: study.ink,
                          ),
                          onPressed: busy || !interactive ? null : settings,
                          child: const Text('Connection settings'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Small paper illustrations echo the folded bird on the desk.
class _StudyIcon extends CustomPainter {
  _StudyIcon(this.index);
  final int index;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    const gold = Color(0xffffb544), sun = Color(0xffffdf7e);
    const mint = Color(0xff91e4cd), teal = Color(0xff147569);
    const coral = Color(0xffe96951), paper = Color(0xfffff4d8);
    canvas.translate(21, 21);
    switch (index) {
      case 0:
        canvas.rotate(-.43);
        final orbit = Rect.fromCenter(
          center: Offset.zero,
          width: 43,
          height: 12,
        );
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = coral;
        canvas.drawArc(orbit, math.pi, math.pi, false, paint);
        paint.style = PaintingStyle.fill;
        canvas.drawCircle(Offset.zero, 14, paint..color = gold);
        canvas.drawCircle(const Offset(-3, -4), 9, paint..color = sun);
        paint
          ..style = PaintingStyle.stroke
          ..color = coral;
        canvas.drawArc(orbit, 0, math.pi, false, paint);
      case 1:
        canvas.rotate(-.14);
        for (final sign in [-1.0, 1.0]) {
          canvas.save();
          canvas.scale(sign, 1);
          canvas.drawPath(
            Path()
              ..moveTo(0, -11)
              ..lineTo(18, -15)
              ..lineTo(18, 13)
              ..lineTo(0, 16)
              ..close(),
            paint..color = coral,
          );
          canvas.drawPath(
            Path()
              ..moveTo(0, -11)
              ..quadraticBezierTo(7, -16, 15, -14)
              ..lineTo(15, 10)
              ..quadraticBezierTo(7, 9, 0, 13)
              ..close(),
            paint..color = sign < 0 ? paper : sun,
          );
          canvas.restore();
        }
        canvas.drawPath(
          Path()
            ..moveTo(5, -13)
            ..lineTo(10, -14)
            ..lineTo(10, 0)
            ..lineTo(7, -3)
            ..lineTo(5, 0)
            ..close(),
          paint..color = coral,
        );
      case 2:
        canvas.rotate(.16);
        final card = RRect.fromLTRBR(
          -16,
          -11,
          16,
          13,
          const Radius.circular(4),
        );
        canvas.drawRRect(card.shift(const Offset(0, -5)), paint..color = teal);
        canvas.rotate(-.33);
        canvas.drawRRect(card.shift(const Offset(0, 2)), paint..color = mint);
        canvas.drawPath(
          Path()
            ..moveTo(-6, 3)
            ..lineTo(-2, 7)
            ..lineTo(7, -2),
          paint
            ..color = teal
            ..strokeWidth = 3
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
    }
  }

  @override
  bool shouldRepaint(_StudyIcon old) => index != old.index;
}
