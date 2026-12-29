import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'home_palette.dart';
import 'lesson_key.dart';
import 'memory.dart';
import 'memory_paper.dart';
import 'observatory.dart';
import 'study.dart';

/// Every idea as a paper bird over a lake. A bird flies higher the better the
/// learner recalls its idea now, and the birds stand in order of their due
/// date, the next one on the left.
class IdeaFlock extends StatefulWidget {
  const IdeaFlock({
    super.key,
    required this.ideas,
    required this.today,
    this.review,
  });

  /// In order of their due date.
  final List<Idea> ideas;
  final DateTime today;

  /// Takes a request to review ideas, in the learner's words, to the tutor.
  final ValueChanged<String>? review;

  @override
  State<IdeaFlock> createState() => _IdeaFlockState();
}

class _IdeaFlockState extends State<IdeaFlock> {
  static const _birds = 28, _rows = 6, _together = 5;
  int chosen = 0;
  bool all = false;

  @override
  Widget build(BuildContext context) {
    final s = Study.of(context);
    final ideas = widget.ideas;
    final flying = ideas.take(_birds).toList();
    final idea = ideas[chosen];
    final muted = TextStyle(color: s.secondary, fontSize: 16);
    final ready = [
      for (final idea in ideas)
        if (daysBetween(widget.today, idea.due.toLocal()) <= 0) idea.name,
    ];
    final due = ready.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(switch (due) {
          0 => 'Nothing to review today.',
          1 => 'One idea is ready to review.',
          _ => '$due ideas are ready to review.',
        }, style: TextStyle(color: s.secondary)),
        const SizedBox(height: 14),
        if (widget.review case final review? when due > 1) ...[
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: LessonKey(
              label: due > _together
                  ? 'Review the first $_together ideas'
                  : 'Review all due ideas',
              tone: KeyTone.accent,
              onPressed: () => review(
                'Help me review ${_listed(ready.take(_together).toList())}. Ask me one question at a time.',
              ),
            ),
          ),
          const SizedBox(height: 18),
        ],
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: memoryPanel(s),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // The rows below say the same to a screen reader or keyboard.
              ExcludeSemantics(
                child: _Lake(
                  ideas: flying,
                  chosen: chosen,
                  choose: (index) => setState(() => chosen = index),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                child: Semantics(
                  liveRegion: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(idea.name, style: s.title(22)),
                      const SizedBox(height: 4),
                      Text(
                        'About ${(idea.strength * 100).round()}% chance that you recall this now. ${dueLabel(context, idea.due, widget.today)}.',
                        style: TextStyle(color: s.ink),
                      ),
                    ],
                  ),
                ),
              ),
              if (widget.review case final review?)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: LessonKey(
                      label: 'Review this idea',
                      onPressed: () => review(
                        'Help me review “${idea.name}”. Start by asking me a question.',
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Divider(height: 1, color: s.rim),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
                child: Unfolding(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (index, row)
                          in ideas.take(all ? ideas.length : _rows).indexed)
                        _row(s, index, row),
                      if (!all && ideas.length > _rows)
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton(
                            onPressed: () => setState(() => all = true),
                            child: Text('Show all ${ideas.length} ideas'),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Text(
                  ideas.length > _birds
                      ? 'The $_birds ideas due soonest are in the picture. Higher birds and fuller moons are easier to recall.'
                      : 'Higher birds and fuller moons are easier to recall. Your tutor returns to an idea when it is due.',
                  style: muted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _row(Study s, int index, Idea idea) {
    final selected = index == chosen;
    final ready = daysBetween(widget.today, idea.due.toLocal()) <= 0;
    return Semantics(
      selected: selected,
      child: TextButton(
        onPressed: () => setState(() => chosen = index),
        style: TextButton.styleFrom(
          foregroundColor: s.ink,
          overlayColor: s.lavender,
          backgroundColor: selected ? s.lavender.withValues(alpha: .16) : null,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
        child: Row(
          children: [
            CustomPaint(
              size: const Size.square(22),
              painter: _MoonPainter(s, _lift(idea.strength)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 16,
                children: [
                  Text(idea.name),
                  Text(
                    dueLabel(context, idea.due, widget.today),
                    style: TextStyle(
                      color: ready ? s.lavender : s.secondary,
                      fontWeight: ready ? FontWeight.w700 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void didUpdateWidget(IdeaFlock old) {
    super.didUpdateWidget(old);
    if (chosen >= widget.ideas.length) chosen = 0;
  }
}

String _listed(List<String> names) =>
    '${names.take(names.length - 1).join(', ')} and ${names.last}';

/// When the tutor comes back to an idea, by calendar day.
String dueLabel(BuildContext context, DateTime due, DateTime today) {
  final days = daysBetween(today, due.toLocal());
  return switch (days) {
    <= 0 => 'Due now',
    1 => 'Due tomorrow',
    <= 30 => 'Due in $days days',
    _ =>
      'Due ${MaterialLocalizations.of(context).formatShortDate(due.toLocal())}',
  };
}

/// How high a bird flies and how full a moon is, from 0 to 1. Ideas become due
/// at a strength of 0.9, so the power spreads the range that matters.
double _lift(double strength) => math.pow(strength, 6).toDouble();

class _MoonPainter extends CustomPainter {
  const _MoonPainter(this.study, this.full);
  final Study study;
  final double full;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.width / 2 - 1;
    final disc = Rect.fromCircle(center: center, radius: r);
    canvas.drawCircle(
      center,
      r,
      Paint()..color = study.lavender.withValues(alpha: .22),
    );
    // The lit half, plus or minus the ellipse of the terminator.
    final half = Path()..addArc(disc, -math.pi / 2, math.pi);
    final terminator = Path()
      ..addOval(
        Rect.fromCenter(
          center: center,
          width: 2 * r * (2 * full - 1).abs(),
          height: 2 * r,
        ),
      );
    canvas.drawPath(
      Path.combine(
        full > .5 ? PathOperation.union : PathOperation.difference,
        half,
        terminator,
      ),
      Paint()
        ..color = study.dark
            ? const Color(0xffffe3b0)
            : const Color(0xffbc712d),
    );
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = study.lavender.withValues(alpha: .6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(_MoonPainter old) =>
      old.study.dark != study.dark || old.full != full;
}

/// The lake before the first idea: one bird waits on the water.
class QuietLake extends StatelessWidget {
  const QuietLake({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Study.of(context);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: memoryPanel(s),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExcludeSemantics(
            child: AspectRatio(
              aspectRatio: 400 / 230,
              child: FittedBox(
                child: CustomPaint(
                  size: const Size(400, 230),
                  painter: _LakePainter(s.dark, const Offset(150, 160)),
                  child: const SizedBox(
                    width: 400,
                    height: 230,
                    child: Stack(
                      children: [
                        Positioned(
                          left: 125,
                          top: 137,
                          child: FoldedBird(size: 50),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Your first bird is waiting', style: s.title(22)),
                const SizedBox(height: 6),
                Text(
                  'No ideas yet. They appear here after you answer questions in a lesson.',
                  style: TextStyle(color: s.secondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Lake extends StatefulWidget {
  const _Lake({
    required this.ideas,
    required this.chosen,
    required this.choose,
  });
  final List<Idea> ideas;
  final int chosen;
  final ValueChanged<int> choose;

  @override
  State<_Lake> createState() => _LakeState();
}

class _LakeState extends State<_Lake> {
  int? near;

  /// Where a bird flies on the 400 by 230 artboard.
  Offset _place(int index) => Offset(
    28 + (index + .5) / widget.ideas.length * 344,
    (160 -
            122 * _lift(widget.ideas[index].strength) +
            7 * math.sin(index * 2.4))
        .clamp(28.0, 164.0),
  );

  int? _nearest(Offset point) {
    int? nearest;
    var reach = 48.0;
    for (var i = 0; i < widget.ideas.length; i++) {
      final distance = (_place(i) - point).distance;
      if (distance < reach) {
        nearest = i;
        reach = distance;
      }
    }
    return nearest;
  }

  void _hover(int? bird) {
    if (bird != near) setState(() => near = bird);
  }

  @override
  Widget build(BuildContext context) {
    final _Lake(:ideas, :chosen, :choose) = widget;
    final still = MediaQuery.disableAnimationsOf(context);
    final quick = still ? Duration.zero : const Duration(milliseconds: 260);
    final size = ideas.length > 12 ? 26.0 : 34.0;
    final dark = Study.of(context).dark;
    final marked = chosen < ideas.length;
    return AspectRatio(
      aspectRatio: 400 / 230,
      child: FittedBox(
        child: SizedBox(
          width: 400,
          height: 230,
          child: MouseRegion(
            cursor: near == null ? MouseCursor.defer : SystemMouseCursors.click,
            onHover: (event) => _hover(_nearest(event.localPosition)),
            onExit: (_) => _hover(null),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) {
                if (_nearest(details.localPosition) case final bird?) {
                  choose(bird);
                }
              },
              // The flock rises once, when the screen opens.
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: still ? 1 : 0, end: 1),
                duration: const Duration(milliseconds: 1100),
                curve: Curves.easeOutCubic,
                builder: (context, risen, _) {
                  Offset rise(Offset place) =>
                      Offset(place.dx, 168 + (place.dy - 168) * risen);
                  Widget bird(int i) {
                    final at = rise(_place(i));
                    return Positioned(
                      key: ValueKey(i),
                      left: at.dx - size / 2,
                      top: at.dy - size / 2,
                      child: AnimatedScale(
                        scale: i == chosen
                            ? 1.45
                            : i == near
                            ? 1.2
                            : 1,
                        duration: quick,
                        curve: Curves.easeOutCubic,
                        child: FoldedBird(size: size),
                      ),
                    );
                  }

                  final flock = Stack(
                    children: [
                      for (var i = 0; i < ideas.length; i++)
                        if (i != chosen) bird(i),
                      if (marked) bird(chosen),
                    ],
                  );
                  if (!marked) {
                    return CustomPaint(
                      painter: _LakePainter(dark, null),
                      child: flock,
                    );
                  }
                  // The mark on the water glides to the chosen bird.
                  return TweenAnimationBuilder<Offset>(
                    tween: Tween(end: _place(chosen)),
                    duration: quick,
                    curve: Curves.easeOutCubic,
                    child: flock,
                    builder: (_, place, child) => CustomPaint(
                      painter: _LakePainter(dark, rise(place)),
                      child: child,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LakePainter extends CustomPainter {
  const _LakePainter(this.dark, this.chosen);
  final bool dark;
  final Offset? chosen;

  @override
  void paint(Canvas canvas, Size size) {
    Color shade(int day, int night) => Color(dark ? night : day);
    const bounds = Rect.fromLTWH(0, 0, 400, 230);
    final gleam = shade(0xfffff8df, 0xffc6bdf0);
    canvas
      ..clipRect(bounds)
      ..drawRect(
        bounds,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              shade(0xffcbbcf0, 0xff232350),
              shade(0xffeac6dc, 0xff4a4687),
              shade(0xffffd2a1, 0xffc77c9b),
            ],
            stops: const [0, .45, .74],
          ).createShader(bounds),
      )
      ..drawCircle(
        const Offset(318, 134),
        46,
        Paint()..color = gleam.withValues(alpha: .28),
      )
      ..drawCircle(
        const Offset(318, 134),
        30,
        Paint()..color = shade(0xfffff6cf, 0xffffe3b0),
      );
    final random = math.Random(11);
    if (dark) {
      for (var i = 0; i < 60; i++) {
        canvas.drawCircle(
          Offset(random.nextDouble() * 400, random.nextDouble() * 110),
          i % 7 == 0 ? 1.5 : .7,
          Paint()..color = gleam,
        );
      }
    }
    void ridge(List<Offset> crest, double foot, Color color) {
      final path = Path()..moveTo(0, foot);
      for (final point in crest) {
        path.lineTo(point.dx, point.dy);
      }
      canvas.drawPath(
        path
          ..lineTo(400, foot)
          ..close(),
        Paint()..color = color,
      );
    }

    ridge(
      const [
        Offset(0, 138),
        Offset(38, 124),
        Offset(84, 150),
        Offset(140, 130),
        Offset(206, 156),
        Offset(262, 142),
        Offset(330, 160),
        Offset(400, 132),
      ],
      176,
      shade(0xffa58fce, 0xff6a5a94),
    );
    ridge(
      const [
        Offset(0, 156),
        Offset(56, 150),
        Offset(118, 168),
        Offset(230, 170),
        Offset(318, 164),
        Offset(400, 150),
      ],
      178,
      shade(0xff765fa9, 0xff3c3c74),
    );
    canvas.drawRect(
      const Rect.fromLTWH(0, 174, 400, 56),
      Paint()..color = shade(0xffc3b1e6, 0xff5b5b9b),
    );
    for (var i = 0; i < 30; i++) {
      final y = 180 + random.nextDouble() * 44;
      final sun = i % 3 == 0;
      final x = sun
          ? 296 + random.nextDouble() * 30
          : random.nextDouble() * 390;
      canvas.drawLine(
        Offset(x, y),
        Offset(x + 6 + random.nextDouble() * 20, y),
        Paint()
          ..color = gleam.withValues(alpha: sun ? .9 : .5)
          ..strokeWidth = sun ? 2 : 1.3
          ..strokeCap = StrokeCap.round,
      );
    }
    // The near shore, with reeds at both ends.
    final shore = Paint()..color = shade(0xff46346f, 0xff181f42);
    canvas.drawPath(
      Path()
        ..moveTo(0, 204)
        ..cubicTo(70, 206, 90, 228, 190, 226)
        ..cubicTo(300, 224, 330, 208, 400, 200)
        ..lineTo(400, 230)
        ..lineTo(0, 230)
        ..close(),
      shore,
    );
    for (var i = 0; i < 14; i++) {
      final left = i.isEven;
      final x = left ? i * 3.4 : 400 - i * 3.4;
      final tall = 14 + random.nextDouble() * 24;
      final top = Offset(x + (left ? 4 : -4), 214 - tall);
      canvas.drawLine(
        Offset(x, 218),
        top,
        Paint()
          ..color = shore.color
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round,
      );
      if (i % 3 == 0) {
        canvas.drawOval(
          Rect.fromCenter(center: top, width: 4, height: 10),
          Paint()..color = shade(0xffe47542, 0xffd98a5e),
        );
      }
    }
    if (chosen case final bird?) {
      // Its height above the water, and the ring it leaves there.
      final mark = Paint()
        ..color = shade(0xff46346f, 0xfffff5e9)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
      for (var y = bird.dy + 26; y < 184; y += 7) {
        canvas.drawLine(Offset(bird.dx, y), Offset(bird.dx, y + 3), mark);
      }
      canvas.drawOval(
        Rect.fromCenter(center: Offset(bird.dx, 189), width: 30, height: 7),
        mark..style = PaintingStyle.stroke,
      );
    }
  }

  @override
  bool shouldRepaint(_LakePainter old) =>
      old.dark != dark || old.chosen != chosen;
}
