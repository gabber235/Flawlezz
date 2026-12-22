// Notebook, on the hard and soft state lesson. The page carries the back and
// forth: the question, the learner's words in their hand, the tutor's short
// reply, and what is still open. Before the scene exists the page already
// holds the two terms; after seventeen turns it holds seven findings.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'look.dart';
import 'moment.dart' show Said;
import 'state_lesson.dart';
import 'state_scene.dart';

const _dock = {
  Turn.open: 'You can already talk.',
  Turn.predict: 'Listening',
  Turn.half: 'Say it, or drag the slider.',
  Turn.reframe: 'Your turn.',
  Turn.lookBack: 'Pick an entry, or go back to now.',
};

class StateNotebookFrame extends StatelessWidget {
  const StateNotebookFrame(this.turn, {super.key});
  final Turn turn;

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
                    child: _Page(turn, desk: desk, header: desk),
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
                  height: math.min(340, h * .41),
                  child: _stage(false),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
                  child: _Page(turn, desk: false, header: false),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _stage(bool desk) {
    final note = switch (turn) {
      Turn.open => null,
      Turn.predict => const StageNote('Held at the crash', glyph: Glyph.hold),
      Turn.half => const StageNote('Try the slider'),
      Turn.reframe => StageNote(pointer[turn]!),
      Turn.lookBack => StageNote('Looking back: ${past[chosen].title}'),
    };
    return Stack(
      children: [
        Positioned.fill(
          child: NetStage(
            key: ValueKey(turn),
            netFor(turn).clear(note == null ? 0 : 44),
            radius: desk ? 28 : 22,
          ),
        ),
        if (note != null)
          Positioned(
            left: 12,
            top: 12,
            right: turn == Turn.lookBack ? 150 : 12,
            child: Align(alignment: Alignment.topLeft, child: note),
          ),
        if (turn == Turn.lookBack)
          const Positioned(right: 12, top: 12, child: BackToNow()),
      ],
    );
  }
}

/// The page: findings so far, then the exchange in progress, newest at the
/// bottom beside the voice.
class _Page extends StatelessWidget {
  const _Page(this.turn, {required this.desk, required this.header});
  final Turn turn;
  final bool desk, header;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final back = turn == Turn.lookBack;
    final shown = switch (turn) {
      Turn.open => 0,
      Turn.predict => 1,
      Turn.half => 2,
      Turn.reframe => 5,
      Turn.lookBack => past.length,
    };
    final gap = SizedBox(height: desk ? 14 : 9);
    Widget ask(String text, {bool old = false}) => Text(
      text,
      style: body(
        desk ? 20 : 16.5,
        old ? look.faint : look.ink,
        w: 650,
        h: 1.28,
      ),
    );
    Widget reply(String lead, String rest) => Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$lead ',
            style: body(desk ? 17 : 15, look.ink, w: 650),
          ),
          TextSpan(text: rest),
        ],
      ),
      style: body(desk ? 17 : 15, look.soft),
    );
    final now = switch (turn) {
      Turn.open => [
        Text(
          'Last time: how a router forwards a packet.',
          style: body(desk ? 16 : 14.5, look.faint),
        ),
        gap,
        ask(tutor[turn]!),
        gap,
        reply(
          'Hard state',
          'is created and removed only by explicit messages.',
        ),
        const SizedBox(height: 6),
        reply(
          'Soft state',
          'is kept only while refreshes keep arriving. A DNS cache entry, a '
              'DHCP lease.',
        ),
      ],
      Turn.predict => [ask(tutor[turn]!), gap, _Words(said[turn]!, desk: desk)],
      Turn.half => [
        ask('10,000 senders, none crash: which costs more?'),
        gap,
        _Words(said[turn]!, desk: desk),
        gap,
        reply(
          'Close.',
          'Bookkeeping is the small cost. Messages are the big one: 40,000 a '
              'minute for soft, 0 for hard.',
        ),
        gap,
        _Open('And if you shorten the refresh to clean up faster?', desk: desk),
      ],
      Turn.reframe => [
        ask(
          'Soft state, router down for 5 minutes. What do the senders keep '
          'doing?',
          old: true,
        ),
        gap,
        _Words(said[turn]!, desk: desk),
        gap,
        reply(
          'My question was unclear.',
          'The timeout runs on the router, so the senders never stopped: each '
              'still refreshes every 15 s. The first one after the reboot puts '
              'the state back.',
        ),
        gap,
        ask('Why do 10,000 of them not cause a storm?'),
      ],
      Turn.lookBack => const <Widget>[],
    };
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
                    'Hard state and soft state',
                    style: body(14, look.faint, w: 600),
                  ),
                ),
                Text(
                  turn == Turn.open ? 'just started' : '14 min',
                  style: body(14, look.faint),
                ),
              ],
            ),
          ),
        Expanded(
          child: SingleChildScrollView(
            reverse: !back,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, state) in past.take(shown).indexed)
                  _Entry(state, desk: desk, chosen: back && i == chosen),
                if (!back && shown > 0)
                  Container(
                    height: 1.5,
                    color: look.line,
                    margin: EdgeInsets.symmetric(vertical: desk ? 14 : 10),
                  ),
                ...now,
              ],
            ),
          ),
        ),
        SizedBox(height: desk ? 14 : 6),
        _Dock(turn, desk: desk),
      ],
    );
  }
}

/// One earlier finding: its still, what was found, how it came up.
class _Entry extends StatelessWidget {
  const _Entry(this.state, {required this.desk, required this.chosen});
  final PastState state;
  final bool desk, chosen;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 3),
      padding: EdgeInsets.symmetric(horizontal: 8, vertical: desk ? 7 : 4),
      decoration: BoxDecoration(
        color: chosen ? look.panel : null,
        borderRadius: BorderRadius.circular(14),
        border: chosen ? Border.all(color: look.voice, width: 2) : null,
      ),
      child: Row(
        children: [
          NetStill(state.net, width: desk ? 84 : 62, radius: 8),
          SizedBox(width: desk ? 14 : 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  state.title,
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
                  state.how,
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
  const _Words(this.words, {required this.desk});
  final Said words;
  final bool desk;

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
            Heard(
              words,
              style: hand(desk ? 18 : 15.5, look.ink),
              maxWidth: box.maxWidth,
            ),
            mark: look.mark,
          ),
        ),
      ),
    );
  }
}

/// The part of a question the learner has not answered yet. It stays on the
/// page, open, until they do.
class _Open extends StatelessWidget {
  const _Open(this.text, {required this.desk});
  final String text;
  final bool desk;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Container(
      padding: EdgeInsets.fromLTRB(14, desk ? 12 : 9, 14, desk ? 13 : 10),
      decoration: BoxDecoration(
        color: look.panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: look.voice, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Still open', style: body(desk ? 14 : 13, look.voice, w: 650)),
          const SizedBox(height: 2),
          Text(text, style: body(desk ? 19 : 16, look.ink, w: 650, h: 1.28)),
        ],
      ),
    );
  }
}

/// Voice at the foot of the page, with typing beside it as the backup.
class _Dock extends StatelessWidget {
  const _Dock(this.turn, {required this.desk});
  final Turn turn;
  final bool desk;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final state = switch (turn) {
      Turn.predict => Voice.listening,
      Turn.lookBack => Voice.quiet,
      _ => Voice.waiting,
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
                _dock[turn]!,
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
