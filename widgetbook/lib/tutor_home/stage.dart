import 'dart:math' as math;

// Keep compatibility with the workspace Flutter SDKs before the Material split.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../lesson_concepts/look.dart';
import 'fixture.dart';

/// The proposal's illustration is the shared element. Stop at the handoff.
class SamplePlot extends StatelessWidget {
  const SamplePlot(this.topic, {super.key});
  final Topic topic;

  @override
  Widget build(BuildContext context) => Hero(
    tag: topic,
    child: CustomPaint(painter: _Plot(Look.of(context), topic)),
  );
}

class _Plot extends CustomPainter {
  _Plot(this.look, this.topic);
  final Look look;
  final Topic topic;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = math.min(size.width / 15, size.height / 10);
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(unit);
    final paint = Paint()
      ..strokeWidth = .16
      ..strokeCap = StrokeCap.round;
    paint.color = look.topicInk(0).withValues(alpha: .5);
    canvas.drawLine(const Offset(-7, 4), const Offset(7, 4), paint);
    final counts = topic == Topic.error
        ? [1, 2, 3, 4, 5, 5, 4, 3, 2, 1]
        : [1, 2, 4, 6, 8, 7, 5, 3, 2, 1];
    for (final (column, count) in counts.indexed) {
      final x = (column - 4.5) * 1.37;
      for (var i = 0; i < count; i++) {
        final center = Offset(x, 3.17 - i * 1.04);
        final color = look.topic(column == 4 ? 2 : 0);
        paint.color = Color.lerp(color, look.edge, .42)!;
        canvas.drawCircle(center, .46, paint);
        paint.color = color;
        canvas.drawCircle(center - const Offset(0, .1), .44, paint);
        paint.color = Colors.white54;
        canvas.drawCircle(center - const Offset(.14, .26), .11, paint);
      }
    }
    if (topic == Topic.interval) {
      paint.color = look.topic(1);
      canvas.drawLine(
        const Offset(-4, 4),
        const Offset(4, 4),
        paint..strokeWidth = .4,
      );
    }
  }

  @override
  bool shouldRepaint(_Plot old) => old.look != look || old.topic != topic;
}

void openStage(BuildContext context, Conversation chat) {
  final look = Look.of(context);
  final duration = MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 480);
  Navigator.of(context).push(
    PageRouteBuilder<void>(
      transitionDuration: duration,
      reverseTransitionDuration: duration,
      transitionsBuilder: (_, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
      pageBuilder: (context, _, _) => Scaffold(
        backgroundColor: look.tint(0, .24),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text('Back to chat', style: body(16, look.ink)),
                  ),
                ),
                Expanded(
                  child: SizedBox.expand(child: SamplePlot(chat.topic!)),
                ),
                Text(
                  chat.topic!.title,
                  style: display(30, look.ink),
                  textAlign: TextAlign.center,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                    chat.task,
                    style: body(18, look.ink),
                    textAlign: TextAlign.center,
                  ),
                ),
                Text(
                  'Stage preview · ${chat.minutes} min',
                  style: body(16, look.soft),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
