// First run. One screen connects a model: a hosted invite code or an own API
// key. Nothing else is a form. The voice model comes down in the background
// while the tutor already asks what the learner wants, answered by typing.
// Once the voice is there the tutor finds out where to start the way it
// always does: by asking a real question about the subject and listening to
// the answer, never by asking the learner to rate themselves. What it notes
// appears on the stage, in the colour of its kind, with a thread from the
// words it came from.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:visual_kit/visual_kit.dart';

import '../lesson_concepts/look.dart';
import '../lesson_concepts/moment.dart' show Said;
import '../lesson_concepts/state_blend.dart';
import '../lesson_concepts/state_scene.dart';
import 'parts.dart';

enum FirstRun { connect, download, spoken, mark }

const firstRunNames = {
  FirstRun.connect: 'a Set up your tutor',
  FirstRun.download: 'b Voice downloads, the tutor starts',
  FirstRun.spoken: 'c The first spoken exchange, a probe',
  FirstRun.mark: 'd How to mark a right answer',
};

const _says = {
  FirstRun.download: 'Connected. What are you learning, and what is it for?',
  FirstRun.spoken:
      'A router keeps an entry for every sender. One sender crashes without '
      'a word. What happens to its entry?',
  FirstRun.mark:
      'One more. When you get something right, how should I mark it?',
};

const _after = {
  FirstRun.download:
      'The voice model is still downloading, so type for now. Talking works '
      'in about 2 minutes.',
  FirstRun.spoken:
      'Your answer tells me where to start. The voice is ready, so say it.',
  FirstRun.mark: 'You can change it later in Settings.',
};

const Map<FirstRun, Said> _heard = {
  FirstRun.spoken: [
    ('It stays, I think, ', null),
    ('the router keeps a table', 1),
    ('. Unless ', null),
    ('it times out', 2),
    (', but then ', null),
    ('who keeps track of the time', 3),
    ('?', null),
  ],
  FirstRun.mark: [
    ('Just say so', 0),
    ('. I do not need more than that.', null),
  ],
};

/// What stands on the stage: the tutor's notes about the learner, or the
/// choices it offers. (kind, the note, key of the heard piece, colour.)
const _cards = {
  FirstRun.spoken: [
    ('Exam', '22 January', null, 0),
    ('Knows', 'Routers keep state per sender', 1, 3),
    ('Reached for', 'A timeout', 2, 2),
    ('Start here', 'Who runs the timer', 3, 1),
  ],
  FirstRun.mark: [
    ('Just say so', '"Right." Then the next thing.', 0, 2),
    ('A small mark', 'A quiet tick on the finding.', null, 2),
    ('A moment', 'A short flourish on the stage.', null, 2),
  ],
};

class FirstRunFrame extends StatelessWidget {
  const FirstRunFrame(this.step, {super.key});
  final FirstRun step;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => step == FirstRun.connect
        ? _Connect(box.biggest)
        : _talk(context, box.biggest),
  );

  Widget _talk(BuildContext context, Size size) {
    final look = Look.of(context), p = StagePalette.of(context);
    final w = size.width, h = size.height;
    final wide = w > h, desk = w >= 1000;
    final m = desk ? 12.0 : 8.0, inset = desk ? 14.0 : 8.0;
    final stage = Rect.fromLTRB(m, m, w - m, h - m);
    final stripW = stage.width - 2 * inset;
    final words = _heard[step];
    final heard = words == null
        ? null
        : Heard(
            words,
            style: VoiceStrip.style(look, dense: !desk),
            picked: (_) => VoiceStrip.style(look, dense: !desk, picked: true),
            maxWidth: VoiceStrip.textWidth(stripW, dense: !desk),
          );
    final stripH = VoiceStrip.heightFor(heard?.size.height ?? 22, dense: !desk);
    final strip = Rect.fromLTRB(
      stage.left + inset,
      stage.bottom - inset - stripH,
      stage.right - inset,
      stage.bottom - inset,
    );
    final clear = desk ? 170.0 : (wide ? 92.0 : 176.0);
    final textL = stage.left + (desk ? 28.0 : 14.0);
    final textTop = stage.top + (desk ? 30.0 : 14.0);

    // The cards stand in one row on a wide stage and in a column on a tall
    // one, in the space between the tutor's line and the strip.
    final cards = _cards[step] ?? const [];
    final n = cards.length;
    final free = Rect.fromLTRB(
      stage.left + (wide ? 28 : 92),
      stage.top + clear,
      stage.right - 28,
      strip.top - (wide ? 30 : 40),
    );
    final gap = desk ? 16.0 : 8.0;
    final cardH = desk ? 84.0 : (wide ? 62.0 : 66.0);
    final cardW = wide
        ? math.min(desk ? 270.0 : 240.0, (free.width - gap * (n - 1)) / n)
        : free.width;
    Rect cardAt(int i) => wide
        ? Rect.fromLTWH(
            free.center.dx -
                (n * cardW + (n - 1) * gap) / 2 +
                i * (cardW + gap),
            free.top + (free.height - cardH) * .4,
            cardW,
            cardH,
          )
        : Rect.fromLTWH(
            free.left,
            free.top +
                math.max(0, free.height - n * cardH - (n - 1) * gap) * .45 +
                i * (cardH + gap),
            cardW,
            cardH,
          );

    return ColoredBox(
      color: look.paper,
      child: Stack(
        children: [
          Positioned.fromRect(
            rect: stage,
            child: FitStage(
              const Net(NetView.blank),
              clear: clear,
              reserve: stripH + inset + 8,
              radius: desk ? 28 : 24,
            ),
          ),
          Positioned(
            left: textL,
            top: textTop,
            width: wide
                ? math.min(stage.width * (desk ? .62 : .78), 760)
                : stage.width - 28,
            height: stage.top + clear - textTop - 6,
            child: Says(
              _says[step]!,
              desk || !wide ? _after[step] : null,
              style: display(
                desk ? 29 : (wide ? 19 : 21),
                p.ink,
              ).copyWith(shadows: haloOf(p)),
              next: body(
                desk ? 16 : 14,
                p.ink.withValues(alpha: .9),
              ).copyWith(shadows: haloOf(p)),
              lines: 4,
            ),
          ),
          if (step == FirstRun.download && wide)
            Positioned(
              right: w - stage.right + inset,
              top: stage.top + inset,
              child: const StageNote('Hosted invite, connected'),
            ),
          for (final (i, (small, text, key, topic)) in cards.indexed)
            Positioned.fromRect(
              rect: cardAt(i),
              child: _Card(
                small,
                text,
                topic,
                chosen: step == FirstRun.mark && key != null,
                fresh: step == FirstRun.spoken && key != null,
                desk: desk,
              ),
            ),
          Positioned.fromRect(
            rect: strip,
            child: VoiceStrip(
              heard: heard,
              typed: step == FirstRun.download
                  ? 'Computer networks. Exam on 22 January'
                  : null,
              caption: step == FirstRun.download
                  ? 'Voice model: 312 of 801 MB'
                  : null,
              progress: step == FirstRun.download ? .39 : null,
              voice: step == FirstRun.spoken ? Voice.listening : Voice.waiting,
              dense: !desk,
              tutor: const [(.05, .34)],
              learner: const [(.4, .96)],
            ),
          ),
          if (heard != null)
            Threads([
              for (final (i, (_, _, key, _)) in cards.indexed)
                if (key != null)
                  if (heard.anchor(key) case final from?)
                    (
                      from: strip.topLeft + VoiceStrip.textAt + from,
                      to: wide
                          ? cardAt(i).bottomCenter + const Offset(0, 5)
                          : cardAt(i).centerLeft + const Offset(-9, 0),
                      color: look.voice,
                    ),
            ]),
        ],
      ),
    );
  }
}

/// A note the tutor made, or a choice it offers.
class _Card extends StatelessWidget {
  const _Card(
    this.small,
    this.text,
    this.topic, {
    required this.chosen,
    required this.fresh,
    required this.desk,
  });
  final String small, text;
  final int topic;
  final bool chosen, fresh, desk;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: desk ? 16 : 12),
      decoration: chunk(
        look,
        color: Color.alphaBlend(look.tint(topic, .16), look.panel),
        edge: look.topic(topic),
        border: chosen ? look.voice : look.topic(topic),
        borderWidth: chosen ? 3 : 2,
        radius: 16,
        depth: 5,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            small,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: body(desk ? 13.5 : 12, look.topicInk(topic), w: 750, h: 1.2),
          ),
          const SizedBox(height: 2),
          Flexible(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: body(desk ? 17 : 14, look.ink, w: 600, h: 1.22),
            ),
          ),
        ],
      ),
    );
  }
}

/// The only form in the app: connect a model.
class _Connect extends StatelessWidget {
  const _Connect(this.size);
  final Size size;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final w = size.width, h = size.height;
    final wide = w > h, desk = w >= 1000;
    final low = wide && !desk;
    final gap = SizedBox(height: desk ? 22 : (low ? 8 : 14));
    final choices = [
      _Choice(
        title: 'Invite code',
        value: 'PINE-4821-MIST',
        hint: '',
        note: 'A free trial with a budget. Lessons run on a hosted key.',
        chosen: true,
        desk: desk,
        topic: 2,
      ),
      _Choice(
        title: 'Own API key',
        value: '',
        hint: 'Paste your key',
        note: 'Stays on this device. Lessons run on your key, at your cost.',
        chosen: false,
        desk: desk,
        topic: 5,
      ),
    ];
    final m = desk ? 12.0 : 8.0;
    return ColoredBox(
      color: look.paper,
      child: Stack(
        children: [
          Positioned.fill(
            left: m,
            top: m,
            right: m,
            bottom: m,
            child: FitStage(const Net(NetView.blank), radius: desk ? 28 : 24),
          ),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 860),
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: desk ? 40 : 20,
                  vertical: desk ? 40 : (low ? 14 : 26),
                ),
                child: Container(
                  padding: EdgeInsets.all(desk ? 34 : (low ? 14 : 18)),
                  decoration: chunk(look, radius: desk ? 30 : 22, depth: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Set up your tutor.',
                        style: display(
                          desk ? 52 : (low ? 24 : 32),
                          look.ink,
                          w: 750,
                        ),
                      ),
                      SizedBox(height: desk ? 10 : 5),
                      Text(
                        'Flawlezz teaches through a language model. Bring an '
                        'invite code or your own API key. Everything else the '
                        'tutor asks by voice.',
                        style: body(desk ? 18 : (low ? 13.5 : 15.5), look.soft),
                      ),
                      gap,
                      if (wide)
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(child: choices[0]),
                              SizedBox(width: desk ? 18 : 10),
                              Expanded(child: choices[1]),
                            ],
                          ),
                        )
                      else ...[
                        choices[0],
                        const SizedBox(height: 10),
                        choices[1],
                      ],
                      gap,
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          InkButton('Connect', dense: low),
                          SizedBox(width: desk ? 20 : 12),
                          Expanded(
                            child: Text(
                              'Lessons are logged in detail to improve the tutor. '
                              'Audio is not kept. You can turn logging off in '
                              'Settings at any time.',
                              style: body(
                                desk ? 14.5 : 12.5,
                                look.faint,
                                h: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (!low) ...[
                        gap,
                        Text(
                          'After you connect, the voice model (801 MB) downloads '
                          'in the background. You can type until it is ready.',
                          style: body(desk ? 14.5 : 12.5, look.faint, h: 1.35),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.title,
    required this.value,
    required this.hint,
    required this.note,
    required this.chosen,
    required this.desk,
    required this.topic,
  });
  final String title, value, hint, note;
  final bool chosen, desk;
  final int topic;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Container(
      padding: EdgeInsets.all(desk ? 20 : 12),
      decoration: chunk(
        look,
        color: chosen ? look.tint(topic, .16) : look.panel,
        edge: chosen ? look.topic(topic) : look.edge,
        border: chosen ? look.topic(topic) : look.line,
        borderWidth: chosen ? 2.5 : 1.5,
        radius: desk ? 22 : 18,
        depth: chosen ? 5 : 3,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, style: body(desk ? 18 : 15, look.ink, w: 650, h: 1.2)),
          SizedBox(height: desk ? 12 : 7),
          Semantics(
            textField: true,
            label: title,
            child: Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: desk ? 11 : 8,
              ),
              decoration: BoxDecoration(
                color: look.paper,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: chosen ? look.soft : look.line),
              ),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: value.isEmpty ? hint : value),
                    if (chosen)
                      TextSpan(
                        text: '|',
                        style: TextStyle(color: look.faint),
                      ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: body(
                  desk ? 18 : 15,
                  value.isEmpty ? look.faint : look.ink,
                  w: value.isEmpty ? 400 : 600,
                  h: 1.2,
                ),
              ),
            ),
          ),
          SizedBox(height: desk ? 12 : 7),
          Text(note, style: body(desk ? 14.5 : 12.5, look.soft, h: 1.35)),
        ],
      ),
    );
  }
}
