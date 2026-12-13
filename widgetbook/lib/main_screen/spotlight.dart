// Direction C, "Spotlight": the whole screen is the stage's sky, night or
// day, and only the current exchange is in full size. Earlier turns shrink
// into a quiet transcript above; the tutor's question is set large; the
// visual sits beside it on a desktop. Voice leads: the dock shows the live
// transcript and a large microphone, with typing one tap away.
import 'package:flutter/widgets.dart';
import 'package:visual_kit/visual_kit.dart';

import 'glyphs.dart';
import 'lesson.dart';
import 'shared.dart';

class _Sky {
  const _Sky({
    required this.top,
    required this.bottom,
    required this.ink,
    required this.soft,
    required this.faint,
    required this.glass,
    required this.glassLine,
    required this.mic,
    required this.onMic,
    required this.wave,
    required this.halo,
  });
  final Color top, bottom, ink, soft, faint, glass, glassLine;
  final Color mic, onMic, wave, halo;

  static _Sky of(StagePalette p) => p.isNight
      ? _Sky(
          top: p.skyTop,
          bottom: p.groundBottom,
          ink: const Color(0xFFFFFFFF),
          soft: const Color(0xFFD3D0FF),
          faint: const Color(0xFFA29EE8),
          glass: const Color(0x261B1950),
          glassLine: const Color(0x33B9B4FF),
          mic: p.gold,
          onMic: p.onGold,
          wave: p.goldLight,
          halo: p.gold.withValues(alpha: .28),
        )
      : _Sky(
          top: const Color(0xFFB4DCFF),
          bottom: p.skyBottom,
          ink: p.ink,
          soft: const Color(0xFF34307E),
          faint: const Color(0xFF4F4A8C),
          glass: const Color(0xA6FFFFFF),
          glassLine: const Color(0x80FFFFFF),
          mic: p.indigoDeep,
          onMic: const Color(0xFFFFFFFF),
          wave: p.indigoDeep,
          halo: p.indigo.withValues(alpha: .18),
        );
}

const _levels = [
  .2,
  .35,
  .6,
  .9,
  .55,
  .75,
  1.0,
  .65,
  .4,
  .7,
  .5,
  .3,
  .55,
  .8,
  .45,
  .25,
  .4,
  .2,
  .12,
  .08,
];

class SpotlightScreen extends StatelessWidget {
  const SpotlightScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final sky = _Sky.of(StagePalette.of(context));
    final current = turns.length - 2;
    final earlier = turns.sublist(0, current);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [sky.top, sky.bottom],
        ),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final wide = isWide(box);
          return LessonVisual(
            builder: (context, card) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Header(sky: sky, wide: wide),
                Expanded(
                  child: SingleChildScrollView(
                    reverse: true,
                    padding: EdgeInsets.symmetric(
                      horizontal: wide ? 56 : 22,
                      vertical: 12,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1120),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _Earlier(sky: sky, turns: earlier, wide: wide),
                            SizedBox(height: wide ? 28 : 20),
                            if (wide)
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    flex: 5,
                                    child: _Current(
                                      sky: sky,
                                      wide: true,
                                      card: card,
                                    ),
                                  ),
                                  const SizedBox(width: 40),
                                  Expanded(flex: 6, child: card()),
                                ],
                              )
                            else ...[
                              _Current(sky: sky, wide: false, card: card),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                _VoiceDock(sky: sky, wide: wide),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.sky, required this.wide});
  final _Sky sky;
  final bool wide;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(wide ? 44 : 14, 14, wide ? 44 : 20, 4),
    child: Row(
      children: [
        Glyph(GlyphKind.back, color: sky.ink),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            lessonTitle,
            style: lexend(15, sky.ink, weight: FontWeight.w500),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Text(lessonParts[currentPart], style: lexend(13, sky.faint)),
      ],
    ),
  );
}

/// Earlier turns as a quiet transcript: small, one or two lines each, with
/// the visual as a small thumbnail line. Scrolling up shows them in full.
class _Earlier extends StatelessWidget {
  const _Earlier({required this.sky, required this.turns, required this.wide});
  final _Sky sky;
  final List<Turn> turns;
  final bool wide;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 640),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final t in turns.skip(wide ? 0 : 2))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 58,
                    child: Text(switch (t.who) {
                      Who.tutor => 'Tutor',
                      Who.learner => 'You',
                      Who.visual => 'Visual',
                    }, style: lexend(12.5, sky.faint, h: 1.5)),
                  ),
                  Expanded(
                    child: Text(
                      t.who == Who.visual && !wide
                          ? 'The launch, shown below'
                          : t.text,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: lexend(
                        13.5,
                        t.who == Who.learner ? sky.ink : sky.soft,
                        h: 1.45,
                      ),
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

/// The exchange that is happening now: the tutor's last point and question.
class _Current extends StatelessWidget {
  const _Current({required this.sky, required this.wide, required this.card});
  final _Sky sky;
  final bool wide;
  final Widget Function({double aspect}) card;

  @override
  Widget build(BuildContext context) {
    final point = turns[turns.length - 2], question = turns.last;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(point.text, style: lexend(wide ? 17 : 16, sky.soft, h: 1.55)),
        SizedBox(height: wide ? 22 : 16),
        if (!wide) ...[card(), const SizedBox(height: 18)],
        Text(question.text, style: fredoka(wide ? 34 : 25, sky.ink, h: 1.22)),
      ],
    );
  }
}

class _VoiceDock extends StatelessWidget {
  const _VoiceDock({required this.sky, required this.wide});
  final _Sky sky;
  final bool wide;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(wide ? 56 : 14, 6, wide ? 56 : 14, 16),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 16, 18, 16),
          decoration: BoxDecoration(
            color: sky.glass,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: sky.glassLine),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Waveform(levels: _levels, color: sky.wave, height: 18),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            'Listening',
                            style: lexend(12.5, sky.faint),
                            maxLines: 1,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      liveDictation,
                      style: fredoka(wide ? 20 : 17, sky.ink, h: 1.3),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _RoundButton(
                sky: sky,
                kind: GlyphKind.keyboard,
                label: 'Type instead',
              ),
              const SizedBox(width: 10),
              Semantics(
                button: true,
                label: 'Stop listening and send',
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: sky.mic,
                    boxShadow: [
                      BoxShadow(
                        color: sky.halo,
                        spreadRadius: 4,
                        blurRadius: 0,
                      ),
                      BoxShadow(
                        color: sky.halo,
                        spreadRadius: 7,
                        blurRadius: 8,
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Glyph(GlyphKind.mic, color: sky.onMic, size: 28),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.sky,
    required this.kind,
    required this.label,
  });
  final _Sky sky;
  final GlyphKind kind;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: sky.glassLine, width: 1.5),
      ),
      alignment: Alignment.center,
      child: Glyph(kind, color: sky.soft, size: 20),
    ),
  );
}
