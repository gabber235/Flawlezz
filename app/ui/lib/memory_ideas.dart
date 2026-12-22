import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'memory.dart';
import 'observatory.dart';
import 'study.dart';

/// Every idea as a paper bird over a lake. A bird flies higher the better the
/// learner recalls its idea now, and the birds stand in order of their due
/// date, the next one on the left.
class IdeaFlock extends StatefulWidget {
  const IdeaFlock({super.key, required this.ideas, required this.today});

  /// In order of their due date.
  final List<Idea> ideas;
  final DateTime today;

  @override
  State<IdeaFlock> createState() => _IdeaFlockState();
}

class _IdeaFlockState extends State<IdeaFlock> {
  static const _birds = 28, _rows = 6;
  int chosen = 0;
  bool all = false;

  @override
  Widget build(BuildContext context) {
    final s = Study.of(context);
    final ideas = widget.ideas;
    final flying = ideas.take(_birds).toList();
    final idea = ideas[chosen];
    final muted = TextStyle(color: s.muted, fontSize: 16);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: s.sheet,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: s.line),
            boxShadow: [BoxShadow(color: s.line, offset: const Offset(0, 4))],
          ),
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
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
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
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          ideas.length > _birds
              ? 'The $_birds ideas due soonest are in the picture. Higher birds are easier to recall.'
              : 'Higher birds are easier to recall. Your tutor returns to an idea when it is due.',
          style: muted,
        ),
        const SizedBox(height: 8),
        for (final (index, row)
            in ideas.take(all ? ideas.length : _rows).indexed)
          Semantics(
            selected: index == chosen,
            child: TextButton(
              onPressed: () => setState(() => chosen = index),
              style: TextButton.styleFrom(
                foregroundColor: s.ink,
                backgroundColor: index == chosen ? s.blush : null,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 16,
                  children: [
                    Text(row.name),
                    Text(
                      dueLabel(context, row.due, widget.today),
                      style: muted.copyWith(
                        color: index == chosen ? s.ink : null,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (!all && ideas.length > _rows)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () => setState(() => all = true),
              child: Text('Show all ${ideas.length} ideas'),
            ),
          ),
      ],
    );
  }

  @override
  void didUpdateWidget(IdeaFlock old) {
    super.didUpdateWidget(old);
    if (chosen >= widget.ideas.length) chosen = 0;
  }
}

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

class _Lake extends StatelessWidget {
  const _Lake({
    required this.ideas,
    required this.chosen,
    required this.choose,
  });
  final List<Idea> ideas;
  final int chosen;
  final ValueChanged<int> choose;

  /// Where a bird flies on the 400 by 230 artboard. Ideas become due at a
  /// strength of 0.9, so the power spreads the range that matters.
  Offset _place(int index) {
    final lift = math.pow(ideas[index].strength, 6).toDouble();
    final sway = 7 * math.sin(index * 2.4);
    return Offset(
      28 + (index + .5) / ideas.length * 344,
      (160 - 122 * lift + sway).clamp(28.0, 164.0),
    );
  }

  @override
  Widget build(BuildContext context) {
    final places = [for (var i = 0; i < ideas.length; i++) _place(i)];
    final size = ideas.length > 12 ? 26.0 : 34.0;
    return AspectRatio(
      aspectRatio: 400 / 230,
      child: FittedBox(
        child: SizedBox(
          width: 400,
          height: 230,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) {
              final tap = details.localPosition;
              var nearest = 0;
              for (var i = 1; i < places.length; i++) {
                if ((places[i] - tap).distance <
                    (places[nearest] - tap).distance) {
                  nearest = i;
                }
              }
              if ((places[nearest] - tap).distance < 48) choose(nearest);
            },
            // The flock rises once, when the screen opens.
            child: TweenAnimationBuilder<double>(
              tween: Tween(
                begin: MediaQuery.disableAnimationsOf(context) ? 1 : 0,
                end: 1,
              ),
              duration: const Duration(milliseconds: 1100),
              curve: Curves.easeOutCubic,
              builder: (context, risen, _) {
                Offset at(int i) =>
                    Offset(places[i].dx, 168 + (places[i].dy - 168) * risen);
                return CustomPaint(
                  painter: _LakePainter(
                    Study.of(context).dark,
                    chosen < places.length ? at(chosen) : null,
                  ),
                  child: Stack(
                    children: [
                      for (var i = 0; i < places.length; i++)
                        if (i != chosen) _bird(at(i), size),
                      if (chosen < places.length)
                        _bird(at(chosen), size * 1.45),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _bird(Offset at, double size) => Positioned(
    left: at.dx - size / 2,
    top: at.dy - size / 2,
    child: FoldedBird(size: size),
  );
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
              shade(0xff66b9bd, 0xff232350),
              shade(0xffb9e0cb, 0xff4a4687),
              shade(0xffffe7ab, 0xffc77c9b),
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
      shade(0xff7bb8a4, 0xff6a5a94),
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
      shade(0xff2d7f77, 0xff3c3c74),
    );
    canvas.drawRect(
      const Rect.fromLTWH(0, 174, 400, 56),
      Paint()..color = shade(0xff8fd0c4, 0xff5b5b9b),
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
    final shore = Paint()..color = shade(0xff123e44, 0xff181f42);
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
        ..color = shade(0xff123e44, 0xfffff5e9)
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
