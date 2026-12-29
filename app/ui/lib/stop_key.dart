import 'package:material_ui/material_ui.dart';

/// Takes the place of Send while the tutor writes, so the learner can step in.
class StopKey extends StatelessWidget {
  const StopKey({
    super.key,
    required this.stop,
    required this.color,
    required this.status,
  });

  /// Null once pressed, until the tutor has really stopped.
  final VoidCallback? stop;
  final Color color;

  /// What the tutor is doing, read aloud as it changes.
  final String status;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    label: status,
    child: IconButton(
      tooltip: 'Stop',
      onPressed: stop,
      style: IconButton.styleFrom(
        minimumSize: const Size.square(46),
        foregroundColor: color,
        disabledForegroundColor: color.withValues(alpha: .5),
        side: BorderSide(color: color.withValues(alpha: .45), width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
      icon: const Icon(Icons.stop_rounded),
    ),
  );
}
