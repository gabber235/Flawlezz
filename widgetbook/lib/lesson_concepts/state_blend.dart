// Blend, on the hard and soft state lesson. Live it is the tape: one full
// stage, one tutor line, the learner's words on a voice strip, and threads
// from the words the tutor picked up to what they changed. What gets settled
// drops into a notebook as a finding. The notebook is closed while the lesson
// runs and pulls open to look back: a pane beside the stage when the screen
// is wide, a sheet from below when it is tall. It also lies open at the
// start, so there is something to read while the scene is drawn.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:visual_kit/visual_kit.dart';

import 'look.dart';
import 'state_lesson.dart';
import 'state_scene.dart';

/// The tutor's line where it differs from the other concepts: at the crash
/// this storyboard shows the moment after the scene played on.
const _line = {
  Turn.predict:
      'Hard stays until a message removes it. Soft is gone after 3 missed '
      'refreshes: 45 s.',
};

const _after = {
  Turn.predict: 'You said about 44 s. It is in the notebook.',
  Turn.half: 'You answered the first half.',
  Turn.reframe:
      'The first refresh after the reboot puts the state back. Why do '
      '10,000 of them not cause a storm?',
};

const _prompt = {
  Turn.open: 'You can already talk.',
  Turn.lookBack: 'Pick a finding to put it back on the stage.',
};

/// What the learner has not answered yet. It is kept with the notebook.
const _openItem = 'What if you shorten the refresh?';

/// Findings in the notebook at each moment.
const _count = {
  Turn.open: 0,
  Turn.predict: 2,
  Turn.half: 3,
  Turn.reframe: 5,
  Turn.lookBack: 7,
};

/// How each finding of the lesson came up, in the order of [past].
const _asked = [
  'Opened the lesson',
  'Asked: a sender crashes, when is its state gone?',
  'Asked: 10,000 senders, none crash, which costs more?',
  'Asked: and if you shorten the refresh?',
  'Asked: the router reboots, what happens with hard state?',
  'Asked: and with soft state, the router down for 5 min?',
  'Asked: why do 10,000 refreshes not cause a storm?',
];

/// What the notebook still holds from the lesson before.
const _lastLesson = [
  ('The longest matching prefix wins', 'You said the most specific route'),
  ('Forwarding keeps no memory between packets', 'You called it stateless'),
];

/// Who spoke where on the visible stretch of the strip: (tutor, learner).
const _spoke = {
  Turn.open: ([(.7, 1.0)], <(double, double)>[]),
  Turn.predict: ([(.05, .3), (.74, 1.0)], [(.34, .7)]),
  Turn.half: ([(.62, 1.0)], [(.2, .56)]),
  Turn.reframe: ([(.1, .3), (.52, 1.0)], [(.36, .46)]),
  Turn.lookBack: (<(double, double)>[], <(double, double)>[]),
};

class StateBlendFrame extends StatelessWidget {
  const StateBlendFrame(this.turn, {super.key});
  final Turn turn;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final size = box.biggest;
      return size.width > size.height
          ? _wide(context, size)
          : _tall(context, size);
    },
  );

  bool get _open => turn == Turn.open || turn == Turn.lookBack;
  bool get _drop => turn == Turn.predict;
  Voice get _voice => turn == Turn.lookBack ? Voice.quiet : Voice.waiting;

  Net get _net => switch (turn) {
    Turn.open => const Net(NetView.terms, bare: true),
    Turn.predict => past[1].net,
    _ => netFor(turn),
  };

  String? get _says => turn == Turn.open ? null : _line[turn] ?? tutor[turn];

  /// Green threads from heard words, the tutor's ink from its note, and a
  /// green one from the open item to the thing that would answer it.
  List<Thread> _threads({
    required Heard? heard,
    required Offset heardXY,
    required Offset? noteAt,
    required Offset? openAt,
    required NetGeo geo,
    required Offset Function(Offset units) toPx,
    required Color voice,
    required Color ink,
  }) => [
    if (heard != null)
      for (final key in heard.boxes.keys)
        if ((heard.anchor(key), heardAt(key, geo)) case (
          final from?,
          final to?,
        ))
          (from: heardXY + from, to: toPx(to), color: voice),
    if ((noteAt, pointAt(turn, geo)) case (final from?, final to?))
      (from: from, to: toPx(to), color: ink),
    if (openAt != null)
      (from: openAt, to: toPx(geo.knob + Offset(0, 15 * geo.k)), color: voice),
  ];

  Widget _wide(BuildContext context, Size size) {
    final look = Look.of(context), p = StagePalette.of(context);
    final w = size.width, h = size.height, desk = w >= 1000;
    final m = desk ? 12.0 : 8.0, inset = desk ? 14.0 : 8.0;
    final paneW = switch (turn) {
      Turn.open => desk ? 520.0 : 372.0,
      Turn.lookBack => desk ? 440.0 : 304.0,
      _ => 0.0,
    };
    final stage = Rect.fromLTRB(m, m, w - paneW - m, h - m);
    final stripH = desk ? 108.0 : 80.0;
    final strip = Rect.fromLTRB(
      stage.left + inset,
      stage.bottom - inset - stripH,
      stage.right - inset,
      stage.bottom - inset,
    );
    final reserve = stripH + inset + 6;
    final clear = switch (turn) {
      Turn.open => 0.0,
      Turn.predict => desk ? 138.0 : 92.0,
      Turn.lookBack => desk ? 176.0 : 98.0,
      Turn.half => desk ? 196.0 : 100.0,
      Turn.reframe => desk ? 196.0 : 114.0,
    };
    final net = _net.clear(clear);
    final lay = StageLayout.fit(
      stage.size,
      compact: false,
      reserveBottom: reserve,
    );
    final geo = NetGeo(lay, net);
    Offset toPx(Offset u) => stage.topLeft + u * lay.scale;

    final mark = desk ? 56.0 : 46.0, markBox = mark + 28;
    final keys = desk ? 42.0 : 38.0;
    final pad = desk ? 16.0 : 9.0, band = desk ? 26.0 : 20.0;
    final trackL = strip.left + 14;
    final trackR = strip.right - 12 - keys - 4 - markBox - 4;
    final trackW = trackR - trackL;
    final textL = stage.left + (desk ? 28.0 : 14.0);
    final textTop = stage.top + (desk ? 30.0 : 14.0);

    final chipW = turn == Turn.half ? (desk ? 372.0 : 300.0) : 0.0;
    final words = said[turn];
    final size_ = desk ? 16.0 : 13.5;
    final heard = words == null
        ? null
        : Heard(
            words,
            style: body(size_, look.ink),
            picked: (_) => body(size_, look.ink, w: 600),
            maxWidth: trackW - (chipW > 0 ? chipW + 18 : 0),
            align: TextAlign.right,
            maxLines: desk ? 1 : 2,
          );
    final rowTop = strip.top + pad - (desk ? 2 : 3);
    final heardXY = Offset(trackR - (heard?.size.width ?? 0), rowTop);
    final note = turn == Turn.reframe ? pointer[turn] : null;
    final noteXY = Offset(textL, stage.top + clear - (desk ? 44 : 38));
    final tabW = desk ? 132.0 : 108.0, tabH = desk ? 40.0 : 34.0;
    final tabRight = w - stage.right + inset;

    return ColoredBox(
      color: look.paper,
      child: Stack(
        children: [
          Positioned.fromRect(
            rect: stage,
            child: NetStage(
              key: ValueKey(turn),
              net,
              reserveBottom: reserve,
              radius: desk ? 28 : 22,
            ),
          ),
          if (_says case final says?)
            Positioned(
              left: textL,
              top: textTop,
              width: math.min(
                stage.width *
                    (desk
                        ? .62
                        : _drop
                        ? .54
                        : .66),
                720,
              ),
              height: stage.top + clear - textTop - (note == null ? 4 : 50),
              child: Says(
                says,
                desk || turn != Turn.reframe ? _after[turn] : null,
                style: display(
                  desk ? 29 : 19,
                  p.ink,
                ).copyWith(shadows: haloOf(p)),
                next: body(
                  desk ? 16 : 13,
                  p.ink.withValues(alpha: .88),
                ).copyWith(shadows: haloOf(p)),
              ),
            ),
          if (note != null)
            Positioned(left: noteXY.dx, top: noteXY.dy, child: StageNote(note)),
          if (!_open)
            Positioned(
              right: tabRight,
              top: stage.top + inset,
              child: NotebookTab(
                _count[turn]!,
                width: tabW,
                height: tabH,
                lit: _drop,
                open: turn == Turn.half,
                glass: true,
              ),
            ),
          if (_drop)
            Positioned(
              right: tabRight + tabW + (desk ? 22 : 12),
              top: stage.top + inset + (desk ? -2 : -1),
              child: _Dropping(
                width: desk ? 316 : 232,
                toward: const Offset(1, 0),
                desk: desk,
              ),
            ),
          Positioned.fromRect(
            rect: strip,
            child: const Glass(child: SizedBox.expand()),
          ),
          Positioned(
            left: trackL,
            width: trackW,
            bottom: h - strip.bottom + pad,
            height: band,
            child: _Trace(turn),
          ),
          if (chipW > 0)
            Positioned(
              left: trackL,
              top: rowTop - 4,
              width: chipW,
              child: OpenChip(_openItem, desk: desk),
            ),
          if (heard != null)
            Positioned(
              left: heardXY.dx,
              top: heardXY.dy,
              child: HeardText(heard, mark: look.mark),
            ),
          if (_prompt[turn] case final prompt?)
            Positioned(
              left: trackL,
              width: trackW,
              top: rowTop,
              child: Text(
                prompt,
                textAlign: TextAlign.right,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: body(size_, look.soft),
              ),
            ),
          Positioned(
            left: trackR + 4,
            top: strip.center.dy - markBox / 2,
            child: VoiceMark(state: _voice, size: mark),
          ),
          Positioned(
            right: w - strip.right + 12,
            top: strip.center.dy - keys / 2,
            child: RoundGlyph(Glyph.keys, label: 'Type instead', size: keys),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: FadeThreadPainter(
                  _threads(
                    heard: heard,
                    heardXY: heardXY,
                    noteAt: note == null ? null : noteXY + const Offset(22, 34),
                    openAt: chipW > 0
                        ? Offset(trackL + chipW - 30, rowTop - 4)
                        : null,
                    geo: geo,
                    toPx: toPx,
                    voice: look.voice,
                    ink: p.ink,
                  ),
                ),
              ),
            ),
          ),
          if (_open)
            Positioned(
              left: w - paneW,
              top: 0,
              right: 0,
              bottom: 0,
              child: Padding(
                padding: desk
                    ? const EdgeInsets.fromLTRB(12, 26, 30, 20)
                    : const EdgeInsets.fromLTRB(6, 10, 14, 6),
                child: _Notebook(turn, desk: desk, dock: false),
              ),
            ),
        ],
      ),
    );
  }

  Widget _tall(BuildContext context, Size size) {
    final look = Look.of(context), p = StagePalette.of(context);
    final w = size.width, h = size.height;
    const m = 8.0, edge = 16.0, row = 72.0, mark = 44.0, keys = 38.0;
    final stage = Rect.fromLTRB(m, m, w - m, h - m);
    final sheetH = switch (turn) {
      Turn.open => h * .62,
      Turn.lookBack => h * .62,
      _ => 0.0,
    };

    final words = said[turn];
    final heard = words == null
        ? null
        : Heard(
            words,
            style: body(15.5, look.ink),
            picked: (_) => body(15.5, look.ink, w: 600),
            maxWidth: w - 2 * edge - 28,
            maxLines: 3,
          );
    final chip = turn == Turn.half;
    final stripH =
        12 +
        (chip ? 44 : 0) +
        (heard == null ? 0 : heard.size.height + 6) +
        row;
    final strip = Rect.fromLTRB(edge, h - edge - stripH, w - edge, h - edge);
    final reserve = _open
        ? sheetH - m + 8
        : h - m - strip.top + 8 + (_drop ? 78 : 0);
    final note = turn == Turn.reframe ? pointer[turn] : null;
    final clear = switch (turn) {
      Turn.open => 0.0,
      Turn.predict => 146.0,
      Turn.half => 166.0,
      Turn.reframe => 212.0,
      Turn.lookBack => 116.0,
    };
    // The kit sizes a scene from the stage's height alone, which sets a
    // tall and narrow stage far too large. Until it also looks at the width,
    // the stage is laid out larger than the screen and scaled down to it.
    const fit = 2 / 3;
    final virtual = stage.size / fit;
    final net = _net.clear(clear / fit);
    final lay = StageLayout.fit(
      virtual,
      compact: false,
      reserveBottom: reserve / fit,
    );
    final geo = NetGeo(lay, net);
    Offset toPx(Offset u) => stage.topLeft + u * lay.scale * fit;

    final chipXY = Offset(strip.left + 12, strip.top + 10);
    final heardXY = Offset(strip.left + 14, strip.top + 12 + (chip ? 44 : 0));
    final noteXY = Offset(m + 12, m + clear - 44);
    final rowTop = strip.bottom - row;

    return ColoredBox(
      color: look.paper,
      child: Stack(
        children: [
          Positioned.fromRect(
            rect: stage,
            child: FittedBox(
              fit: BoxFit.fill,
              child: SizedBox.fromSize(
                size: virtual,
                child: NetStage(
                  key: ValueKey(turn),
                  net,
                  reserveBottom: reserve / fit,
                  radius: 26 / fit,
                ),
              ),
            ),
          ),
          if (_says case final says?)
            Positioned(
              left: m + 16,
              right: m + 16,
              top: m + 18,
              height: clear - 18 - (note == null ? 6 : 52),
              child: Says(
                says,
                _after[turn],
                style: display(20, p.ink).copyWith(shadows: haloOf(p)),
                next: body(
                  13.5,
                  p.ink.withValues(alpha: .88),
                ).copyWith(shadows: haloOf(p)),
                lines: 4,
              ),
            ),
          if (note != null)
            Positioned(
              left: noteXY.dx,
              top: noteXY.dy,
              right: m + 12,
              child: Align(
                alignment: Alignment.topLeft,
                child: StageNote(note),
              ),
            ),
          if (!_open) ...[
            Positioned.fromRect(
              rect: strip,
              child: const Glass(radius: 24, child: SizedBox.expand()),
            ),
            if (chip)
              Positioned(
                left: chipXY.dx,
                top: chipXY.dy,
                right: w - strip.right + 12,
                child: const OpenChip(_openItem, desk: false),
              ),
            if (heard != null)
              Positioned(
                left: heardXY.dx,
                top: heardXY.dy,
                child: HeardText(heard, mark: look.mark),
              ),
            Positioned(
              left: strip.left + 12,
              top: rowTop + (row - keys) / 2,
              child: NotebookTab(
                _count[turn]!,
                width: 70,
                height: keys,
                label: false,
                lit: _drop,
                open: chip,
              ),
            ),
            Positioned(
              left: strip.left + 12 + 70 + 10,
              right: w - strip.right + 12 + keys + 2 + mark + 28 + 2,
              top: rowTop + (row - 24) / 2,
              height: 24,
              child: _Trace(turn),
            ),
            Positioned(
              right: w - strip.right + 12 + keys + 2,
              top: rowTop + (row - mark - 28) / 2,
              child: VoiceMark(state: _voice, size: mark),
            ),
            Positioned(
              right: w - strip.right + 12,
              top: rowTop + (row - keys) / 2,
              child: const RoundGlyph(
                Glyph.keys,
                label: 'Type instead',
                size: keys,
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: FadeThreadPainter(
                    _threads(
                      heard: heard,
                      heardXY: heardXY,
                      noteAt: note == null
                          ? null
                          : noteXY + const Offset(22, 34),
                      openAt: chip ? chipXY + const Offset(44, 0) : null,
                      geo: geo,
                      toPx: toPx,
                      voice: look.voice,
                      ink: p.ink,
                    ),
                  ),
                ),
              ),
            ),
          ],
          if (_drop)
            Positioned(
              left: strip.left + 2,
              bottom: h - strip.top + 14,
              child: const _Dropping(
                width: 272,
                toward: Offset(0, 1),
                desk: false,
              ),
            ),
          if (_open)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: sheetH,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: look.paper,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                  border: Border.all(color: look.line),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x33000000),
                      blurRadius: 24,
                      offset: Offset(0, -6),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                  child: Column(
                    children: [
                      Container(
                        width: 44,
                        height: 5,
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: look.line,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      Expanded(child: _Notebook(turn, desk: false, dock: true)),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// What the tutor says now, and the sentence after it.
class Says extends StatelessWidget {
  const Says(
    this.says,
    this.after, {
    super.key,
    required this.style,
    required this.next,
    this.lines = 3,
  });
  final String says;
  final String? after;
  final TextStyle style, next;
  final int lines;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Flexible(
        flex: 3,
        child: Text(
          says,
          style: style,
          maxLines: lines,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      if (after case final after?) ...[
        const SizedBox(height: 7),
        Flexible(
          flex: 2,
          child: Text(
            after,
            style: next,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    ],
  );
}

/// The sound on the strip: the tutor's voice quiet, the learner's in green.
class _Trace extends StatelessWidget {
  const _Trace(this.turn);
  final Turn turn;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final (tutor, learner) = _spoke[turn]!;
    return Stack(
      children: [
        Positioned.fill(
          child: Wave(color: look.faint, rest: look.line, loud: tutor),
        ),
        Positioned.fill(
          child: Wave(
            color: look.voice,
            rest: const Color(0x00000000),
            loud: learner,
          ),
        ),
      ],
    );
  }
}

typedef Thread = ({Offset from, Offset to, Color color});

/// Threads that do not cross what the scene shows: a long one is drawn fully
/// only where it leaves and where it arrives, and stays a faint trace over
/// the scene in between.
class FadeThreadPainter extends CustomPainter {
  FadeThreadPainter(this.threads);
  final List<Thread> threads;

  static const _solid = 40.0, _fade = 70.0, _rest = .13;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (:from, :to, :color) in threads) {
      final bend = (to.dy - from.dy) * .45;
      final path = Path()
        ..moveTo(from.dx, from.dy)
        ..cubicTo(from.dx, from.dy + bend, to.dx, to.dy - bend, to.dx, to.dy);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8;
      for (final metric in path.computeMetrics()) {
        final length = metric.length;
        if (length < 2 * (_solid + _fade)) {
          canvas.drawPath(path, paint..color = color.withValues(alpha: .85));
          continue;
        }
        const steps = 56;
        for (var i = 0; i < steps; i++) {
          final a = length * i / steps, b = length * (i + 1) / steps;
          final near = math.min((a + b) / 2, length - (a + b) / 2);
          final t = ((near - _solid) / _fade).clamp(0.0, 1.0);
          canvas.drawPath(
            metric.extractPath(a, b + .5),
            paint..color = color.withValues(alpha: .85 + (_rest - .85) * t),
          );
        }
      }
      canvas
        ..drawCircle(from, 3, Paint()..color = color)
        ..drawCircle(to, 4.5, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(FadeThreadPainter old) => true;
}

/// The closed notebook: how many findings it holds, and a dot when a question
/// is still open in it.
class NotebookTab extends StatelessWidget {
  const NotebookTab(
    this.count, {
    super.key,
    required this.width,
    required this.height,
    this.label = true,
    this.lit = false,
    this.open = false,
    this.glass = false,
  });
  final int count;
  final double width, height;
  final bool label, lit, open, glass;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final size = height > 36 ? 14.5 : 13.0;
    final inside = FittedBox(
      fit: BoxFit.scaleDown,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomPaint(
              size: const Size(17, 16),
              painter: PagesPainter(look.ink),
            ),
            const SizedBox(width: 7),
            if (label) ...[
              Text('Notebook', style: body(size, look.ink, w: 600, h: 1.1)),
              const SizedBox(width: 6),
            ],
            Text('$count', style: body(size, look.soft, w: 650, h: 1.1)),
            if (open) ...[
              const SizedBox(width: 6),
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: look.voice,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ],
        ),
      ),
    );
    final ring = DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(height / 2),
        border: Border.all(
          color: lit ? look.voice : look.line,
          width: lit ? 2.5 : 1,
        ),
      ),
      child: glass
          ? Glass(
              radius: height / 2,
              child: Center(child: inside),
            )
          : DecoratedBox(
              decoration: BoxDecoration(
                color: look.panel,
                borderRadius: BorderRadius.circular(height / 2),
              ),
              child: Center(child: inside),
            ),
    );
    return Semantics(
      button: true,
      label:
          'Open the notebook, $count findings'
          '${open ? ', 1 question still open' : ''}',
      child: SizedBox(width: width, height: height, child: ring),
    );
  }
}

class PagesPainter extends CustomPainter {
  PagesPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    final page = RRect.fromRectAndRadius(
      Rect.fromLTWH(3, 1, size.width - 4, size.height - 2),
      const Radius.circular(2.5),
    );
    canvas
      ..drawRRect(page, line)
      ..drawLine(const Offset(1, 4), const Offset(5, 4), line)
      ..drawLine(Offset(1, size.height - 4), Offset(5, size.height - 4), line)
      ..drawLine(
        Offset(8, size.height * .4),
        Offset(size.width - 4, size.height * .4),
        line,
      )
      ..drawLine(
        Offset(8, size.height * .64),
        Offset(size.width - 6, size.height * .64),
        line,
      );
  }

  @override
  bool shouldRepaint(PagesPainter old) => old.color != color;
}

/// A finding on its way into the notebook, with where it was a moment ago
/// still faintly behind it.
class _Dropping extends StatelessWidget {
  const _Dropping({
    required this.width,
    required this.toward,
    required this.desk,
  });
  final double width;
  final Offset toward;
  final bool desk;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    Widget ghost(double far, double alpha) => Positioned.fill(
      child: Transform.translate(
        offset: -toward * far,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: look.voice.withValues(alpha: alpha),
              width: 1.5,
            ),
          ),
        ),
      ),
    );
    return Transform.rotate(
      angle: -.022,
      child: SizedBox(
        width: width,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            ghost(16, .22),
            ghost(8, .45),
            FindingCard(
              past[1],
              asked: null,
              desk: desk,
              chosen: true,
              solid: true,
            ),
          ],
        ),
      ),
    );
  }
}

/// A question the learner has not answered yet, kept beside the notebook.
class OpenChip extends StatelessWidget {
  const OpenChip(this.text, {super.key, required this.desk});
  final String text;
  final bool desk;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final size = desk ? 14.5 : 13.0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: look.panel,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: look.voice, width: 1.5),
      ),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: 'Still open  ',
              style: body(size, look.voice, w: 650, h: 1.25),
            ),
            TextSpan(text: text),
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: body(size, look.ink, w: 600, h: 1.25),
      ),
    );
  }
}

/// The notebook pulled open. At the start it holds the last lesson and
/// today's question; later the findings of this lesson, one of them chosen
/// and back on the stage.
class _Notebook extends StatelessWidget {
  const _Notebook(this.turn, {required this.desk, required this.dock});
  final Turn turn;
  final bool desk, dock;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final back = turn == Turn.lookBack;
    Widget label(String text) => Padding(
      padding: EdgeInsets.only(bottom: desk ? 8 : 5),
      child: Text(text, style: body(desk ? 14 : 12.5, look.faint, w: 650)),
    );
    Widget term(String name, String what) => Padding(
      padding: EdgeInsets.only(top: desk ? 10 : 6),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$name ',
              style: body(desk ? 17 : 14.5, look.ink, w: 650),
            ),
            TextSpan(text: what),
          ],
        ),
        style: body(desk ? 17 : 14.5, look.soft),
      ),
    );
    final page = back
        ? [
            label('This lesson, oldest first'),
            for (final (i, state) in past.indexed)
              FindingCard(
                state,
                asked: desk || i == chosen ? _asked[i] : null,
                desk: desk,
                chosen: i == chosen,
                tag: i == chosen
                    ? 'On the stage'
                    : desk
                    ? state.ago
                    : null,
              ),
          ]
        : [
            label('Last lesson: how a router forwards a packet'),
            for (final (title, how) in _lastLesson)
              FindingCard.plain(title, how, desk: desk),
            SizedBox(height: desk ? 18 : 10),
            label('Today'),
            Text(
              tutor[turn]!,
              style: display(desk ? 25 : 18.5, look.ink, h: 1.22),
            ),
            term(
              'Hard state',
              'is created and removed only by explicit messages.',
            ),
            term(
              'Soft state',
              'is kept only while refreshes keep arriving. A DNS cache entry, '
                  'a DHCP lease.',
            ),
          ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.only(bottom: desk ? 12 : 6),
          child: Row(
            children: [
              Flexible(
                flex: 4,
                child: Text(
                  'Notebook',
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  softWrap: false,
                  style: display(desk ? 21 : 17, look.ink),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  !back
                      ? 'just started'
                      : desk
                      ? '7 findings, 14 min'
                      : '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: body(desk ? 14 : 12.5, look.faint),
                ),
              ),
              if (back) const BackToNow(),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: page,
            ),
          ),
        ),
        if (dock) ...[
          const SizedBox(height: 4),
          Row(
            children: [
              VoiceMark(state: back ? Voice.quiet : Voice.waiting, size: 40),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  _prompt[turn]!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: body(13.5, look.soft, h: 1.25),
                ),
              ),
              const SizedBox(width: 8),
              const RoundGlyph(Glyph.keys, label: 'Type instead', size: 38),
            ],
          ),
        ],
      ],
    );
  }
}

/// One finding: a still of the scene as it was, what was found with its
/// number, what the learner said in their hand, and how it came up.
class FindingCard extends StatelessWidget {
  const FindingCard(
    PastState this.state, {
    super.key,
    required this.asked,
    required this.desk,
    required this.chosen,
    this.tag,
    this.solid = false,
  }) : title = null,
       how = null;

  /// A finding from an earlier lesson, kept without its still.
  const FindingCard.plain(
    String this.title,
    String this.how, {
    super.key,
    required this.desk,
  }) : state = null,
       asked = null,
       chosen = false,
       tag = null,
       solid = false;

  final PastState? state;
  final String? title, how, asked, tag;
  final bool desk, chosen, solid;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Container(
      margin: EdgeInsets.only(bottom: desk ? 6 : 4),
      padding: EdgeInsets.symmetric(horizontal: 8, vertical: desk ? 8 : 5),
      decoration: BoxDecoration(
        color: solid ? look.paper : look.panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: chosen ? look.voice : look.line,
          width: chosen ? 2 : 1,
        ),
        boxShadow: solid
            ? const [
                BoxShadow(
                  color: Color(0x38000000),
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: Row(
        children: [
          if (state case final state?) ...[
            NetStill(state.net, width: desk ? 84 : 60, radius: 8),
            SizedBox(width: desk ? 12 : 9),
          ] else
            const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  state?.title ?? title!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: body(desk ? 15.5 : 13.5, look.ink, w: 600, h: 1.25),
                ),
                Text(
                  state?.how ?? how!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: hand(desk ? 14 : 12.5, look.soft, h: 1.3),
                ),
                if (asked case final asked?)
                  Text(
                    asked,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: body(desk ? 12.5 : 11.5, look.faint, h: 1.3),
                  ),
              ],
            ),
          ),
          if (tag case final tag?) ...[
            const SizedBox(width: 8),
            Text(
              tag,
              style: body(
                desk ? 12.5 : 11.5,
                chosen ? look.voice : look.faint,
                w: chosen ? 650 : 400,
                h: 1.2,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
