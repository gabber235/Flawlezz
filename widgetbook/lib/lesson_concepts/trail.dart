// Concept "Trail": nothing but the world. The stage fills the screen and
// everything lives in it: the tutor's sentence is written on the sky, your
// words rise from the voice mark and the ones the tutor picked up stay on the
// things they made. Nothing is stored beside the scene, because the meadow
// keeps what you tried. Looking back is stepping back: the view widens and
// the earlier throws still stand where you left them, along a trail that
// only exists behind you.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:visual_kit/visual_kit.dart';

import 'look.dart';
import 'moment.dart';

/// What the stakes keep of what was said.
const _kept = {55: '“maybe 40”', 35: '“say 60”'};

class TrailFrame extends StatelessWidget {
  const TrailFrame(this.beat, {super.key});
  final Beat beat;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = box.maxWidth, h = box.maxHeight;
      final wide = w > h, desk = w >= 1000;
      final mark = desk ? 60.0 : 48.0;
      final foot = desk ? 18.0 : (wide ? 4.0 : 14.0);
      final reserve = wide ? mark + 28 + foot + 40 : 0.0;
      final back = beat == Beat.lookBack;
      return Stack(
        children: [
          Positioned.fill(
            child: back
                ? MomentStage(
                    key: const ValueKey('trail'),
                    history[3].shot,
                    radius: 0,
                    scene: (v) => _wideShot(v, wide: wide),
                  )
                : MomentStage(
                    key: ValueKey(beat),
                    shotFor(beat).clear(
                      desk ? 78 : (wide ? 50 : 150),
                      groundAt: wide ? null : .56,
                    ),
                    reserveBottom: reserve,
                    radius: 0,
                    extras: (v, f) => _written(v, f, wide: wide),
                  ),
          ),
          if (back)
            Positioned(
              right: desk ? 24 : 12,
              top: desk ? 24 : 12,
              child: const BackToNow(),
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: foot,
            child: Center(
              child: VoiceMark(
                size: mark,
                state: switch (beat) {
                  Beat.ask => Voice.waiting,
                  Beat.listen => Voice.listening,
                  _ => Voice.quiet,
                },
              ),
            ),
          ),
          if (!back)
            Positioned(
              left: desk ? 24 : 14,
              bottom: foot + 14,
              child: RoundGlyph(
                Glyph.path,
                label: 'Step back along the trail',
                size: desk ? 46 : 42,
                glass: true,
              ),
            ),
          Positioned(
            right: desk ? 24 : 14,
            bottom: foot + 14,
            child: RoundGlyph(
              Glyph.keys,
              label: 'Type instead',
              size: desk ? 46 : 42,
              glass: true,
            ),
          ),
        ],
      );
    },
  );

  /// What is written into the scene: the tutor's sentence on the sky, the
  /// learner's words on the ground, and the kept words on their things.
  List<Widget> _written(SceneView v, Field f, {required bool wide}) {
    final lay = v.layout, p = v.palette;
    final across = lay.right - lay.left;
    // Under the distance posts on a wide stage, above the voice mark on a
    // tall one.
    final foot = wide ? f.ground + 34 : lay.height - 112;
    final from = wide ? Alignment.topCenter : Alignment.bottomCenter;
    final said = switch (beat) {
      Beat.listen => saidPrediction,
      Beat.adapt => saidMoon,
      _ => null,
    };
    Color pick(int key) => key == 0 ? p.mintInk : angleInk(p, f.shot, key);
    return [
      SceneText(
        [tutorLine[beat]!, if (wide) ?tutorMore[beat]].join(' '),
        x: lay.left,
        y: wide ? 26 : 30,
        anchor: Alignment.topLeft,
        role: TextRole.caption,
        size: wide ? null : 19,
        maxWidth: math.min(across, 640),
        maxLines: 6,
      ),
      if (beat == Beat.ask)
        SceneText(
          'say where each one lands, or drag a stake',
          x: lay.width / 2,
          y: foot,
          anchor: from,
          maxWidth: across,
          maxLines: 2,
        ),
      if (said != null)
        Place(
          x: lay.width / 2,
          y: foot,
          anchor: from,
          child: SizedBox(
            width: math.min(across - (wide ? 150 : 0), 780),
            child: Text.rich(
              TextSpan(
                children: [
                  for (final (text, key) in said)
                    TextSpan(
                      text: text,
                      style: key == null
                          ? null
                          : TextStyle(
                              color: pick(key),
                              decoration: TextDecoration.underline,
                              decorationColor: pick(key),
                              decorationThickness: 2,
                            ),
                    ),
                ],
              ),
              textAlign: TextAlign.center,
              style: hand(17, p.ink).copyWith(shadows: haloOf(p)),
            ),
          ),
        ),
      if (beat == Beat.listen || beat == Beat.reveal)
        for (final a in f.shot.guesses.keys)
          Place(
            x: f.stakeTop(a, v.input('g$a')).dx,
            y: f.stakeTop(a, v.input('g$a')).dy - 5,
            anchor: Alignment.bottomCenter,
            child: Text(
              _kept[a]!,
              style: hand(14.5, pick(a), h: 1.1).copyWith(shadows: haloOf(p)),
            ),
          ),
      if (beat == Beat.adapt)
        Place(
          x: f.earth.dx,
          y: f.earth.dy + 34,
          anchor: Alignment.topCenter,
          child: Text(
            '“only on Earth?”',
            style: hand(14.5, p.ink, h: 1.1).copyWith(shadows: haloOf(p)),
          ),
        ),
    ];
  }
}

/// The wide shot: the same meadow from further back. Each earlier throw
/// stands where it was made, the trail runs on to where the lesson is now
/// (the Moon, up in the sky), and nothing is drawn ahead of it.
Widget _wideShot(SceneView v, {required bool wide}) {
  final lay = v.layout, p = v.palette, night = p.isNight;
  final w = lay.width, h = lay.height;
  final ground = h * (wide ? (h < 520 ? .54 : .6) : .56);
  final sites = history.take(4).toList();
  final pitch = wide ? (lay.right - lay.left - 30) / sites.length : 176.0;
  final end = lay.right - (wide ? 30 : 6);
  final high = math.min(ground - (wide ? 118 : 250), 190.0);
  final moon = Offset(wide ? w * .86 : w * .74, wide ? h * .17 : h * .3);
  final trailY = ground + (h < 520 ? 100 : 116);

  final parts = <Widget>[], signs = <Widget>[], dots = <Shape>[];
  for (final (i, past) in sites.indexed) {
    final left = end - (sites.length - i) * pitch;
    final f = Field(
      Rect.fromLTRB(left, ground - high, left + pitch - 30, ground),
      past.shot,
      k: .8,
      labels: false,
    );
    parts.addAll(throwParts(v, f));
    dots.add(
      Shape.circle(Offset(f.x0, trailY), 5, fill: Fill.solid(p.mint), glow: 5),
    );
    signs
      ..add(
        SceneText(
          past.title,
          x: left + 4,
          y: ground + 14,
          anchor: Alignment.topLeft,
          role: TextRole.value,
          size: 14,
          maxWidth: pitch - 26,
          maxLines: 2,
        ),
      )
      ..add(
        Place(
          x: left + 4,
          y: ground + 56,
          anchor: Alignment.topLeft,
          child: SizedBox(
            width: pitch - 26,
            child: Text(
              past.how,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: hand(
                12.5,
                p.inkSoft,
                h: 1.25,
              ).copyWith(shadows: haloOf(p)),
            ),
          ),
        ),
      );
  }
  final first = end - sites.length * pitch + 9, last = end - pitch + 9;
  final ink = night ? const Color(0xFFFFFFFF) : p.ink;
  return Stack(
    children: [
      Landscape(
        horizon: ground,
        hills: true,
        trees: const [.03, .49, .98],
        grass: true,
        rim: true,
      ),
      Sketch([
        // The trail behind you, and its last stretch up to the Moon.
        Shape.line(
          Offset(first, trailY),
          Offset(last, trailY),
          stroke: p.mint,
          strokeWidth: 2.4,
          dash: const [2, 8],
        ),
        Shape.path(
          SketchPath.cubic(
            Offset(last, trailY),
            Offset(last + pitch * .9, trailY),
            Offset(moon.dx + 60, ground),
            moon + const Offset(0, 30),
          ),
          stroke: p.mint,
          strokeWidth: 2.4,
          dash: const [2, 8],
        ),
        ...dots,
        Shape.circle(
          moon,
          28,
          fill: Fill.vertical(
            const Color(0xFFF4F2FF),
            night ? const Color(0xFFB7B3DA) : const Color(0xFFCFCBE8),
          ),
          glow: 16,
          shadow: true,
        ),
        for (final (dx, dy, r) in [
          (-9.0, -6.0, 6.0),
          (8.0, 5.0, 4.5),
          (-3.0, 12.0, 3.0),
        ])
          Shape.circle(
            moon + Offset(dx, dy),
            r,
            fill: const Fill.solid(Color(0x33211F63)),
          ),
        Shape.line(
          moon + const Offset(6, -26),
          moon + const Offset(6, -46),
          stroke: ink,
          strokeWidth: 1.8,
        ),
        Shape.polygon([
          moon + const Offset(6, -46),
          moon + const Offset(22, -42),
          moon + const Offset(6, -37),
        ], fill: Fill.solid(p.mint)),
      ]),
      ...parts,
      ...signs,
      SceneText(
        'you are here now',
        x: moon.dx - 40,
        y: moon.dy,
        anchor: Alignment.centerRight,
        role: TextRole.label,
      ),
      SceneText(
        'The meadow keeps what you tried. Tap a throw to stand there again.',
        x: lay.left,
        y: wide ? 26 : 30,
        anchor: Alignment.topLeft,
        role: TextRole.caption,
        size: wide ? null : 19,
        maxWidth: math.min(lay.right - lay.left - (wide ? 190 : 0), 600),
        maxLines: 4,
      ),
    ],
  );
}
