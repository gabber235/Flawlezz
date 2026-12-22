// Concept "Notebook": the stage, and beside it a page the tutor keeps. The
// page is not a conversation: it holds findings. Each entry is a still of the
// stage, what was found, and how it came up, with the learner's own words in
// their hand and the pieces the tutor picked up marked with a highlighter.
// Looking back is reading the page; choosing an entry puts it on the stage.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'look.dart';
import 'moment.dart';

const _dock = {
  Beat.ask: 'Say it, or drag a stake.',
  Beat.listen: 'Listening',
  Beat.reveal: 'Ask, or say what to try next.',
  Beat.adapt: 'Ask, or say what to try next.',
  Beat.lookBack: 'Pick an entry, or go back to now.',
};

/// The entry the stage shows when looking back.
const _chosen = 1;

class NotebookFrame extends StatelessWidget {
  const NotebookFrame(this.beat, {super.key});
  final Beat beat;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return ColoredBox(
      color: look.paper,
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth, h = box.maxHeight;
          final desk = w >= 1000;
          if (w > h) {
            return Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.all(desk ? 14 : 8),
                    child: _stage(desk),
                  ),
                ),
                SizedBox(
                  width: desk ? 440 : 312,
                  child: Padding(
                    padding: desk
                        ? const EdgeInsets.fromLTRB(14, 26, 32, 20)
                        : const EdgeInsets.fromLTRB(8, 12, 16, 8),
                    child: _Page(beat, desk: desk, header: desk),
                  ),
                ),
              ],
            );
          }
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                child: SizedBox(
                  height: math.min(330, h * .4),
                  child: _stage(false),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
                  child: _Page(beat, desk: false, header: false),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _stage(bool desk) {
    final note = switch (beat) {
      Beat.ask || Beat.listen => const StageNote(
        'Held until you call it',
        glyph: Glyph.hold,
      ),
      Beat.adapt => const StageNote('Moon gravity, 1.6 m/s²'),
      Beat.lookBack => StageNote('Looking back: ${history[_chosen].title}'),
      Beat.reveal => null,
    };
    return Stack(
      children: [
        Positioned.fill(
          child: MomentStage(
            key: ValueKey(beat),
            shotFor(beat).clear(note == null ? 0 : 44),
            radius: desk ? 28 : 22,
          ),
        ),
        if (note != null)
          Positioned(
            left: 12,
            top: 12,
            right: beat == Beat.lookBack ? 150 : 12,
            child: Align(alignment: Alignment.topLeft, child: note),
          ),
        if (beat == Beat.lookBack)
          const Positioned(right: 12, top: 12, child: BackToNow()),
      ],
    );
  }
}

/// The page: findings so far, newest at the bottom beside the voice.
class _Page extends StatelessWidget {
  const _Page(this.beat, {required this.desk, required this.header});
  final Beat beat;
  final bool desk, header;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final back = beat == Beat.lookBack;
    final past = switch (beat) {
      Beat.adapt => 4,
      Beat.lookBack => history.length,
      _ => 3,
    };
    final (said, title, why) = switch (beat) {
      Beat.listen => (saidPrediction, null, null),
      Beat.reveal => (saidPrediction, tutorLine[beat], tutorMore[beat]),
      Beat.adapt => (saidMoon, tutorLine[beat], tutorMore[beat]),
      _ => (null, null, null),
    };
    final asks = beat == Beat.ask || beat == Beat.listen || beat == Beat.reveal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (header)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Projectile motion',
                    style: body(14, look.faint, w: 600),
                  ),
                ),
                Text('12 min', style: body(14, look.faint)),
              ],
            ),
          ),
        Expanded(
          child: SingleChildScrollView(
            reverse: !back,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, entry) in history.take(past).indexed)
                  _Entry(entry, desk: desk, chosen: back && i == _chosen),
                if (!back) ...[
                  Container(
                    height: 1.5,
                    color: look.line,
                    margin: EdgeInsets.symmetric(vertical: desk ? 16 : 11),
                  ),
                  if (asks)
                    Text(
                      tutorLine[Beat.ask]!,
                      style: body(desk ? 22 : 17.5, look.ink, w: 650, h: 1.28),
                    ),
                  if (said != null)
                    Padding(
                      padding: EdgeInsets.only(
                        top: asks ? (desk ? 16 : 10) : 0,
                      ),
                      child: _Words(said, size: desk ? 18 : 15.5),
                    ),
                  if (title != null) ...[
                    SizedBox(height: desk ? 16 : 10),
                    Text(
                      title,
                      style: body(desk ? 19 : 16.5, look.ink, w: 650, h: 1.3),
                    ),
                    const SizedBox(height: 4),
                    Text(why!, style: body(desk ? 16 : 14.5, look.soft)),
                  ],
                ],
              ],
            ),
          ),
        ),
        SizedBox(height: desk ? 14 : 6),
        _Dock(beat, desk: desk),
      ],
    );
  }
}

/// One earlier finding: its still, what was found, how it came up.
class _Entry extends StatelessWidget {
  const _Entry(this.past, {required this.desk, required this.chosen});
  final Past past;
  final bool desk, chosen;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: EdgeInsets.symmetric(horizontal: 8, vertical: desk ? 8 : 5),
      decoration: BoxDecoration(
        color: chosen ? look.panel : null,
        borderRadius: BorderRadius.circular(14),
        border: chosen ? Border.all(color: look.voice, width: 2) : null,
      ),
      child: Row(
        children: [
          Still(past.shot, width: desk ? 84 : 62, radius: 8),
          SizedBox(width: desk ? 14 : 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  past.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: body(
                    desk ? 15.5 : 14,
                    chosen ? look.ink : look.soft,
                    w: 600,
                    h: 1.25,
                  ),
                ),
                Text(
                  past.how,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: hand(desk ? 14 : 12.5, look.faint, h: 1.3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The learner's words in their own hand, with a green rule beside them and
/// a highlighter over what the tutor picked up.
class _Words extends StatelessWidget {
  const _Words(this.said, {required this.size});
  final Said said;
  final double size;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: look.voice, width: 3)),
      ),
      child: Padding(
        padding: const EdgeInsets.only(left: 12),
        child: LayoutBuilder(
          builder: (context, box) => HeardText(
            Heard(said, style: hand(size, look.ink), maxWidth: box.maxWidth),
            mark: look.mark,
          ),
        ),
      ),
    );
  }
}

/// Voice at the foot of the page, with typing beside it as the backup.
class _Dock extends StatelessWidget {
  const _Dock(this.beat, {required this.desk});
  final Beat beat;
  final bool desk;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final state = switch (beat) {
      Beat.ask => Voice.waiting,
      Beat.listen => Voice.listening,
      _ => Voice.quiet,
    };
    return Row(
      children: [
        VoiceMark(state: state, size: desk ? 54 : 44),
        const SizedBox(width: 4),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: desk ? 24 : 18,
                child: Wave(
                  color: look.voice,
                  rest: look.line,
                  loud: state == Voice.listening ? const [(.0, 1.0)] : const [],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _dock[beat]!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: body(desk ? 14.5 : 13, look.soft, h: 1.2),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        RoundGlyph(Glyph.keys, label: 'Type instead', size: desk ? 42 : 38),
      ],
    );
  }
}
