part of 'connection.dart';

class _MethodBar extends StatelessWidget {
  const _MethodBar({
    required this.study,
    required this.invite,
    required this.onChanged,
  });
  final Study study;
  final bool invite;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: study.sheet,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: study.line, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: invite ? 1 : 0),
          duration: formSlideTime(context),
          curve: Curves.easeInOutCubic,
          builder: (context, t, _) => Stack(
            children: [
              Positioned.fill(
                child: FractionallySizedBox(
                  alignment: AlignmentDirectional(2 * t - 1, 0),
                  widthFactor: .5,
                  child: DecoratedBox(
                    key: const ValueKey('connection-thumb'),
                    decoration: BoxDecoration(
                      color: study.accent,
                      borderRadius: BorderRadius.circular(15),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: .16),
                          offset: const Offset(0, 2),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  for (final code in [false, true])
                    Expanded(
                      child: Semantics(
                        selected: code == invite,
                        inMutuallyExclusiveGroup: true,
                        child: TextButton(
                          style: TextButton.styleFrom(
                            animationDuration: Duration.zero,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 10,
                            ),
                            minimumSize: const Size(0, 48),
                            foregroundColor: Color.lerp(
                              study.ink,
                              study.onAccent,
                              code ? t : 1 - t,
                            ),
                            // Saving pauses the tabs. The chosen one keeps its
                            // color on the filled thumb.
                            disabledForegroundColor: Color.lerp(
                              study.muted,
                              study.onAccent,
                              code ? t : 1 - t,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(15),
                            ),
                          ),
                          onPressed: onChanged == null
                              ? null
                              : () {
                                  if (code != invite) onChanged!(code);
                                },
                          child: Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            children: [
                              if (MediaQuery.textScalerOf(context).scale(16) <
                                  22)
                                Icon(
                                  code
                                      ? Icons.mail_outline_rounded
                                      : Icons.key_rounded,
                                  size: 20,
                                ),
                              Text(code ? 'Invite' : 'My key'),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
