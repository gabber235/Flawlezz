import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'added_text.dart';
import 'home_palette.dart';
import 'keys.dart';
import 'lesson_canvas.dart';
import 'lesson_ink.dart';
import 'lesson_key.dart';
import 'copyable.dart';
import 'covered.dart';
import 'lesson_notebook.dart';
import 'lesson_page.dart';
import 'lesson_sheet.dart';
import 'lesson_wrap.dart';
import 'observatory.dart';
import 'picture.dart';
import 'question.dart';
import 'stop_key.dart';
import 'study.dart';
import 'voice.dart';
import 'voice_controls.dart';
import 'voice_text.dart';

typedef Exchange = ({
  int order,
  String request,

  /// Where the picture shown with [request] can be loaded from.
  String? picture,

  /// The title of the Library text added to [request].
  String? material,
  String reply,
  StudyQuestion? question,
});

extension Answered on Exchange {
  /// Whether the learner said or showed something to get this reply.
  bool get answered =>
      request.isNotEmpty || picture != null || material != null;
}

enum LessonPhase { ready, sending, connecting, writing, interrupted, blocked }

/// The current exchange, its answer and an on-demand notebook. The circuit
/// experiment still supplies its own page and bench.
class LessonStage extends StatefulWidget {
  const LessonStage({
    super.key,
    required this.payment,
    required this.exchanges,
    required this.phase,
    required this.draft,
    required this.send,
    required this.reconnect,
    required this.leave,
    this.stop,
    this.stopping = false,
    this.title,
    this.notice,
    this.retryReply = false,
    this.manage,
    this.activity,
    this.tutorFirst = false,
    this.illustration,
    this.finished = false,
    this.finish,
    this.finishing = Finishing.idle,
    this.bench,
    this.openNetwork,
    this.canvas,
    this.networkTurn,
    this.picture,
    this.material,
    this.addMaterial,
    this.dropMaterial,
    this.drawing,
    this.spoken,
  });

  final String payment;

  /// Holds what was said for the draft, for the tutor to hear.
  final SpokenAnswer? spoken;

  /// What the lesson is about, once that is known.
  final String? title;
  final List<Exchange> exchanges;
  final LessonPhase phase;
  final TextEditingController draft;
  final VoidCallback send, reconnect, leave;
  final String? notice, activity;

  /// Opens the connections, when another one would bring the reply.
  final VoidCallback? manage;

  /// Stops the reply being written. Without it the learner can only wait.
  final VoidCallback? stop;

  /// The learner pressed Stop and the tutor has not stopped yet.
  final bool stopping;

  /// The connection is fine, but no reply came.
  final bool retryReply;
  final bool tutorFirst;
  final Widget? Function(Exchange turn)? illustration;
  final bool finished;

  /// Ends the lesson for good. Without it the lesson only offers a way out.
  final VoidCallback? finish;
  final Finishing finishing;

  /// The circuit demo beside the conversation. It is built when first
  /// opened and then stays alive across turns, also while out of sight.
  final Widget? bench;
  final ValueChanged<Exchange>? openNetwork;
  final CanvasBuilder? canvas;
  final int? networkTurn;

  /// The picture that goes with the draft. Without it none can be added.
  final PictureDraft? picture;

  /// The title of the Library text that goes with the draft.
  final String? material;

  /// Opens the Library to pick one. Without it none can be added.
  final VoidCallback? addMaterial;
  final VoidCallback? dropMaterial;

  /// Adds what the learner just drew, while they have not shown it yet.
  final PictureSource? drawing;

  @override
  State<LessonStage> createState() => _LessonStageState();
}

class _LessonStageState extends State<LessonStage> {
  int? past;
  bool open = false;
  bool atBench = false;
  bool benchBuilt = false;
  final answering = FocusNode();
  final _line = GlobalKey();
  bool wrapping = false;
  late final voice = VoiceController(null, widget.spoken)
    ..addListener(_speechChanged);
  late final lifecycle = AppLifecycleListener(
    onInactive: voice.loseFocus,
    onHide: voice.hide,
  );

  void _speechChanged() => setState(() {});

  Exchange? get latest => widget.exchanges.lastOrNull;
  Exchange? get current =>
      widget.exchanges.where((e) => e.order == past).firstOrNull ?? latest;
  bool get reviewing => current != latest;

  bool get _working => switch (widget.phase) {
    LessonPhase.sending ||
    LessonPhase.connecting ||
    LessonPhase.writing => true,
    _ => false,
  };

  /// The next answer can be written ahead while the tutor is at work or out of
  /// reach. Only an answer that is on its way stays as it was sent.
  bool get _writable => switch (widget.phase) {
    LessonPhase.ready ||
    LessonPhase.connecting ||
    LessonPhase.writing ||
    LessonPhase.interrupted => true,
    LessonPhase.sending || LessonPhase.blocked => false,
  };

  bool get _unsent =>
      widget.draft.text.trim().isNotEmpty ||
      widget.picture?.held == true ||
      widget.material != null;

  @override
  void initState() {
    super.initState();
    lifecycle;
    if (widget.tutorFirst && widget.exchanges.isEmpty) voice.opening();
    HardwareKeyboard.instance.addHandler(_escape);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A page, menu or question now covers this screen, which stays mounted.
    if (!TickerMode.valuesOf(context).enabled ||
        ModalRoute.isCurrentOf(context) == false) {
      voice.settle();
    }
  }

  @override
  void didUpdateWidget(LessonStage old) {
    super.didUpdateWidget(old);
    // The lesson cannot be finished yet. What stands in the way is there.
    if (old.finishing == Finishing.saving &&
        widget.finishing == Finishing.idle &&
        !widget.finished) {
      wrapping = false;
    }
    if (widget.draft != old.draft) {
      voice.changeDraft();
    } else if (!_writable || widget.finished != old.finished) {
      // The answer line is gone.
      voice.silence();
    } else if (voice.reading &&
        latest?.order != old.exchanges.lastOrNull?.order) {
      voice.silence();
    }
    if (widget.phase == LessonPhase.ready && old.phase != LessonPhase.ready) {
      if (latest case final turn? when _spokenTurn(turn).isNotEmpty) {
        voice.replied(turn.order, _spokenTurn(turn), here: _present);
      }
    }
  }

  @override
  void dispose() {
    lifecycle.dispose();
    voice.dispose();
    HardwareKeyboard.instance.removeHandler(_escape);
    answering.dispose();
    super.dispose();
  }

  /// Escape closes the notebook, then goes back to the latest turn. It works
  /// wherever the focus is, because sending an answer drops it.
  bool _escape(KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape ||
        !(open || reviewing || wrapping) ||
        !widget.draft.value.composing.isCollapsed ||
        Covered.hides(context) ||
        ModalRoute.isCurrentOf(context) == false) {
      return false;
    }
    open
        ? _toggle()
        : wrapping
        ? _keepGoing()
        : _toLatest();
    return true;
  }

  void _toggle() {
    voice.settle();
    FocusScope.of(context).unfocus();
    setState(() => open = !open);
    if (!open) _backToAnswer();
  }

  /// Back at the answer line, a keyboard can go on where it was.
  void _backToAnswer() {
    if (!hasKeys) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _writable && !open && !reviewing && !wrapping) {
        answering.requestFocus();
      }
    });
  }

  void _show(Exchange turn) {
    voice.settle();
    setState(() {
      past = turn == latest ? null : turn.order;
      atBench = false;
    });
  }

  void _toggleBench() {
    voice.settle();
    FocusScope.of(context).unfocus();
    setState(() {
      atBench = !atBench;
      benchBuilt = true;
      open = false;
      past = null;
    });
  }

  /// There is something to look back on once the learner has answered.
  VoidCallback? get _wrapUp =>
      widget.finish == null ||
          widget.phase == LessonPhase.blocked ||
          !widget.exchanges.skip(1).any((turn) => turn.answered)
      ? null
      : () {
          voice.settle();
          FocusScope.of(context).unfocus();
          setState(() {
            wrapping = true;
            open = false;
            past = null;
          });
        };

  void _keepGoing() {
    if (widget.finishing == Finishing.saving) return;
    setState(() => wrapping = false);
    if (hasKeys) answering.requestFocus();
  }

  void _toLatest() {
    setState(() => past = null);
    _backToAnswer();
  }

  bool _parting = false;

  /// What was said until now stays in the answer.
  Future<void> _leave() async {
    if (_parting) return;
    if (voice.dictating) {
      _parting = true;
      await voice.partWith();
      _parting = false;
      if (!mounted) return;
    }
    voice.silence();
    widget.leave();
  }

  /// While the learner speaks, this hands over like its key does.
  void _send() {
    if (widget.phase != LessonPhase.ready) return;
    if (voice.dictating) return voice.handOver(_handOver);
    voice
      ..silence()
      ..dismiss()
      ..sent(latest?.order);
    widget.send();
  }

  /// Sends the last words too, unless the lesson has moved on without them.
  /// Then they stay in the answer line.
  VoidCallback get _handOver {
    final answered = latest?.order;
    return () {
      if (latest?.order == answered) _send();
    };
  }

  /// What the reading voice says for [turn], with its question.
  static String _spokenTurn(Exchange turn) {
    final parts = [
      if (turn.reply.isNotEmpty) turn.reply,
      if (turn.question case final question?) question.prompt,
    ];
    final aloud = saysFormulas(parts.join(' '));
    return [
      for (final part in parts) spokenText(part, aloud: aloud),
    ].join('\n\n');
  }

  /// Whether the learner is at the latest turn, with the app in front.
  bool get _present =>
      !reviewing &&
      !open &&
      !wrapping &&
      !atBench &&
      !Covered.hides(context) &&
      ModalRoute.isCurrentOf(context) != false &&
      switch (WidgetsBinding.instance.lifecycleState) {
        null || AppLifecycleState.resumed || AppLifecycleState.inactive => true,
        _ => false,
      };

  /// Offers the latest finished turn, with its question, to the reading voice.
  Widget? _readAloud(Study study) {
    final turn = latest;
    if (!voice.available ||
        turn == null ||
        reviewing ||
        widget.phase != LessonPhase.ready) {
      return null;
    }
    return ReadAloudButton(
      voice: voice,
      accent: _voiceAccent(study),
      text: _spokenTurn(turn),
    );
  }

  Color _voiceAccent(Study study) =>
      widget.canvas == null ? study.lavender : study.accent;

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    if (widget.canvas case final canvas?) {
      final turn =
          current ??
          (
            order: -1,
            request: '',
            reply: widget.tutorFirst
                ? 'Opening your lesson…'
                : 'What would you like to learn?',
            picture: null,
            material: null,
            question: null,
          );
      const chalk = Study.board();
      final phone = MediaQuery.sizeOf(context).width < 620;
      final large = readsLarge(context);
      final writing = !reviewing && widget.phase == LessonPhase.writing;
      final question = turn.question;
      return Theme(
        data: chalk.theme,
        child: LessonCanvas(
          title: widget.title ?? 'Lesson',
          payment: widget.payment,
          wrapUp: _wrapUp,
          keepGoing: wrapping ? _keepGoing : null,
          type: _writable && !reviewing && !open && !wrapping ? _type : null,
          order: turn.order,
          answered: turn.reply.isNotEmpty || turn.question != null,
          notebook: current == null ? null : _toggle,
          dismiss: open
              ? _toggle
              : wrapping
              ? _keepGoing
              : reviewing
              ? _toLatest
              : null,
          sent: wrapping
              ? const SizedBox.shrink()
              : Copyable(
                  text: () => turn.request,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (turn.picture case final shown?) ...[
                        LearnerPicture(
                          shown,
                          width: phone ? 104 : 176,
                          height: phone ? 78 : 132,
                        ),
                        const SizedBox(height: 8),
                      ],
                      if (turn.material case final title?) ...[
                        AddedText(title),
                        const SizedBox(height: 8),
                      ],
                      if (turn.request.isNotEmpty) ...[
                        Text(
                          turn.request,
                          style: TextStyle(
                            fontFamily: Study.hand,
                            color: const Color(0xff9aeacb),
                            fontSize: phone
                                ? 17
                                : large
                                ? 20
                                : 19,
                          ),
                        ),
                        if (!phone) SizedBox(height: large ? 14 : 8),
                      ],
                    ],
                  ),
                ),
          words: wrapping
              ? const SizedBox.shrink()
              : Copyable(
                  text: () => tutorWords(turn),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (turn.reply.isNotEmpty)
                        TutorText(
                          turn.reply,
                          complete: !writing,
                          size: phone
                              ? 17
                              : large
                              ? 21
                              : 19,
                          question: phone
                              ? 22
                              : large
                              ? 32
                              : 29,
                        )
                      else if (writing && question == null)
                        WritingPencil(width: phone ? 84 : 120),
                      if (question != null) ...[
                        if (turn.reply.isNotEmpty)
                          SizedBox(height: phone ? 14 : 22),
                        if (question.diagram case final drawing?)
                          Semantics(
                            label: drawing.description,
                            child: TutorText(
                              question.prompt,
                              complete: true,
                              size: phone
                                  ? 17
                                  : large
                                  ? 21
                                  : 19,
                              question: phone
                                  ? 22
                                  : large
                                  ? 32
                                  : 29,
                            ),
                          )
                        else if (question.kind == 'number' && !reviewing)
                          TutorText(
                            question.prompt,
                            complete: true,
                            size: phone
                                ? 17
                                : large
                                ? 21
                                : 19,
                            question: phone
                                ? 22
                                : large
                                ? 32
                                : 29,
                          )
                        else
                          _question(turn)!,
                      ],
                      if (_readAloud(chalk) case final key?) ...[
                        SizedBox(height: phone ? 4 : 8),
                        key,
                      ],
                    ],
                  ),
                ),
          child: CanvasScene(
            voice: voice,
            board: NotificationListener<CanvasLeaving>(
              onNotification: (leaving) {
                leaving.wait(voice.partWith());
                return true;
              },
              child: canvas(() {
                setState(() {
                  past = null;
                  open = false;
                });
                answering.requestFocus();
              }),
            ),
            focus: answering,
            bare:
                widget.finished &&
                widget.phase == LessonPhase.ready &&
                !reviewing &&
                widget.notice == null,
            wrapping: wrapping,
            reply: wrapping
                ? LessonWrap(
                    exchanges: widget.exchanges,
                    finishing: widget.finishing,
                    finish: widget.finish!,
                    keepGoing: _keepGoing,
                  )
                : reviewing
                ? _review(turn)
                : _foot(chalk, true),
            history: !open
                ? null
                : LessonNotebook(
                    exchanges: widget.exchanges,
                    current: current,
                    choose: (turn) {
                      _show(turn);
                      _toggle();
                    },
                    wrapUp: _wrapUp,
                  ),
            closeHistory: _toggle,
          ),
        ),
      );
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (popped || Covered.hides(context)) return;
        if (open) {
          _toggle();
        } else if (reviewing) {
          _toLatest();
        } else if (atBench) {
          _toggleBench();
        } else {
          _leave();
        }
      },
      child: Scaffold(
        backgroundColor: study.paper,
        body: TutorSky(
          reading: true,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: open ? 1 : 0),
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 420),
            curve: Curves.easeInOutCubic,
            builder: (context, amount, _) => Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: 1080 + 360 * amount),
                child: LayoutBuilder(
                  builder: (context, box) {
                    final wide = box.maxWidth >= 900;
                    final compact = box.maxHeight < 420;
                    return Padding(
                      padding: compact
                          ? const EdgeInsets.all(6)
                          : wide
                          ? const EdgeInsets.fromLTRB(28, 18, 28, 24)
                          : const EdgeInsets.fromLTRB(12, 8, 12, 12),
                      child: Column(
                        children: [
                          if (box.maxHeight >= 210 || open) ...[
                            _bar(study, box.maxWidth),
                            SizedBox(height: compact ? 4 : 12),
                          ],
                          Expanded(
                            child: LayoutBuilder(
                              builder: (context, space) {
                                // Reveal the index at its final measure so titles
                                // never wrap and unwrap while it slides into view.
                                final rail = wide ? 336.0 : space.maxWidth;
                                return Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    Offstage(
                                      offstage: !wide && open && amount == 1,
                                      child: ExcludeFocus(
                                        excluding: !wide && open,
                                        child: IgnorePointer(
                                          ignoring: !wide && open,
                                          child: Padding(
                                            padding: EdgeInsets.only(
                                              right: wide ? 360 * amount : 0,
                                            ),
                                            child: _sheet(study, box, compact),
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (amount > 0 || open)
                                      Positioned(
                                        top: 0,
                                        bottom: 0,
                                        width: rail,
                                        right: -(1 - amount) * rail,
                                        child: IgnorePointer(
                                          ignoring: !open,
                                          child: ExcludeFocus(
                                            excluding: !open,
                                            child: LessonNotebook(
                                              exchanges: widget.exchanges,
                                              current: current,
                                              choose: (turn) {
                                                _show(turn);
                                                if (!wide) {
                                                  setState(() => open = false);
                                                }
                                              },
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _bar(Study study, double width) => Row(
    children: [
      IconButton(
        tooltip: 'Leave lesson',
        onPressed: _leave,
        color: study.ink,
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        icon: const Icon(Icons.arrow_back_rounded),
      ),
      const SizedBox(width: 4),
      Expanded(
        child: atBench
            ? Tooltip(
                message:
                    'Circuit demo. Replies are scripted and use no credit.',
                child: Text(
                  width < 470 ? 'Demo' : 'Circuit demo',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: study.title(width < 470 ? 16 : 22),
                ),
              )
            : Row(
                children: [
                  if (width >= 630) ...[
                    // A short title leaves the rest to the row, so the keys
                    // stay at the edge of the page.
                    Flexible(
                      flex: 3,
                      child: Text(
                        widget.title ?? 'Lesson',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: study.title(24),
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 19,
                      color: study.rim,
                      margin: const EdgeInsets.symmetric(horizontal: 18),
                    ),
                  ],
                  Flexible(
                    child: Text(
                      widget.payment,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: study.secondary, fontSize: 15),
                    ),
                  ),
                ],
              ),
      ),
      if (widget.bench != null) ...[
        const SizedBox(width: 8),
        LessonKey(
          onPressed: _toggleBench,
          icon: atBench ? Icons.article_outlined : Icons.cable_rounded,
          label: width < 630
              ? null
              : atBench
              ? 'Lesson'
              : 'Circuit demo',
          tooltip: atBench ? 'Back to the lesson' : 'Open the circuit demo',
        ),
      ],
      if (latest != null) ...[
        const SizedBox(width: 8),
        // Large text takes the room of the payment first.
        ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: width - (widget.bench == null ? 90 : 148),
          ),
          child: LessonKey(
            onPressed: _toggle,
            icon: open ? Icons.close_rounded : Icons.menu_book_rounded,
            label: open ? 'Close' : 'Notebook',
          ),
        ),
      ],
    ],
  );

  Widget _sheet(Study study, BoxConstraints box, bool compact) {
    final turn = current;
    final writing = !reviewing && widget.phase == LessonPhase.writing;
    final body = Column(
      children: [
        Expanded(
          child: _withBench(
            turn == null
                ? OpeningPage(
                    widget.tutorFirst
                        ? 'Opening your lesson…'
                        : 'What would you like to learn?',
                    compact: compact,
                  )
                : LessonPage(
                    key: ValueKey(turn.order),
                    turn: turn,
                    complete: !writing,
                    writing: writing,
                    compact: compact,
                    answering: answering,
                    illustration: widget.illustration?.call(turn),
                    question: _question(turn),
                    readAloud: _readAloud(study),
                  ),
          ),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: VoicePinned.room(
              voice,
              box.maxHeight *
                  (compact || AnswerKeys.crowd(context, voice) ? .52 : .38),
            ),
          ),
          child: LayoutBuilder(
            builder: (context, page) => VoicePinned(
              voice: voice,
              accent: _voiceAccent(study),
              maxWidth: turn == null ? double.infinity : 680,
              padding: EdgeInsets.symmetric(
                horizontal: pageEdge(page.maxWidth, compact: compact) - 2,
              ),
              child: SingleChildScrollView(
                // A long notice must not push the answer line out of reach.
                reverse: true,
                padding: EdgeInsets.fromLTRB(
                  pageEdge(page.maxWidth, compact: compact),
                  compact ? 2 : 6,
                  pageEdge(page.maxWidth, compact: compact) - 4,
                  compact
                      ? 6
                      : isRoomy(page.maxWidth)
                      ? 22
                      : 14,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: turn == null ? double.infinity : 680,
                    ),
                    child: reviewing ? _review(turn!) : _foot(study, compact),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
    return LessonSheet(
      order: turn?.order,
      under: turn == null ? 0 : widget.exchanges.indexOf(turn),
      child: body,
    );
  }

  Widget _withBench(Widget page) {
    final bench = widget.bench;
    if (bench == null) return page;
    Widget layer(Widget child, {required bool shown}) => Offstage(
      offstage: !shown,
      child: TickerMode(
        enabled: shown,
        child: ExcludeFocus(excluding: !shown, child: child),
      ),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        layer(page, shown: !atBench),
        if (benchBuilt)
          layer(
            Padding(
              padding: const EdgeInsets.all(3),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(21),
                ),
                child: bench,
              ),
            ),
            shown: atBench,
          ),
      ],
    );
  }

  Widget? _question(Exchange turn) {
    final question = turn.question;
    if (question == null) return null;
    if (reviewing) {
      // A past question should never edit or echo the current answer.
      return TutorText(
        [
          question.prompt,
          if (question.unit case final unit?) 'Unit: $unit',
        ].join('\n'),
        complete: true,
        size: 19,
        question: 25,
      );
    }
    if (question.setup != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TutorText(question.prompt, complete: true, size: 19, question: 25),
          if (widget.openNetwork != null &&
              widget.networkTurn != turn.order) ...[
            const SizedBox(height: 14),
            FilledButton.icon(
              icon: const Icon(Icons.hub_outlined),
              label: const Text('Open network'),
              onPressed: widget.phase == LessonPhase.ready
                  ? () {
                      FocusScope.of(context).unfocus();
                      voice.settle();
                      setState(() => open = false);
                      widget.openNetwork!(turn);
                    }
                  : null,
            ),
          ],
        ],
      );
    }
    return QuestionPanel(
      question: question,
      draft: widget.draft,
      editNumber: answering.requestFocus,
      enabled: widget.phase == LessonPhase.ready,
    );
  }

  Widget _review(Exchange turn) {
    final at = widget.exchanges.indexOf(turn);
    return Row(
      children: [
        LessonKey(
          onPressed: at == 0 ? null : () => _show(widget.exchanges[at - 1]),
          icon: Icons.chevron_left_rounded,
          tooltip: 'Previous page',
        ),
        const SizedBox(width: 8),
        LessonKey(
          onPressed: () => _show(widget.exchanges[at + 1]),
          icon: Icons.chevron_right_rounded,
          tooltip: 'Next page',
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: LessonKey(
              onPressed: _toLatest,
              label: 'Back to current page',
              tone: KeyTone.accent,
            ),
          ),
        ),
      ],
    );
  }

  /// The canvas keeps its answer box tight around the Send key. What has no key
  /// beside it needs this much more to sit in the middle.
  static const _keyInset = 11.0;

  Widget _foot(Study study, bool compact) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _Unfold(
        child: switch (widget.notice) {
          null => null,
          final notice => Padding(
            padding: widget.canvas == null
                ? const EdgeInsets.only(bottom: 10)
                : const EdgeInsets.only(top: 8, right: _keyInset, bottom: 10),
            child: Semantics(
              liveRegion: true,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: study.gold.withValues(alpha: .1),
                  border: Border.all(color: study.gold.withValues(alpha: .34)),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            size: 20,
                            color: study.gold,
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              notice,
                              style: TextStyle(
                                color: study.ink,
                                fontSize: 16,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (widget.phase == LessonPhase.interrupted)
                        Wrap(
                          children: [
                            for (final (label, go) in [
                              (
                                widget.retryReply ? 'Try again' : 'Reconnect',
                                widget.reconnect,
                              ),
                              if (widget.manage case final manage?)
                                ('Manage connections', manage),
                            ])
                              TextButton(
                                onPressed: go,
                                style: TextButton.styleFrom(
                                  foregroundColor: study.ink,
                                  minimumSize: const Size(48, 44),
                                  textStyle: const TextStyle(
                                    fontFamily: Study.reading,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                child: Text(label),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        },
      ),
      switch (widget.phase) {
        LessonPhase.blocked => Padding(
          padding: widget.canvas == null
              ? EdgeInsets.zero
              : const EdgeInsets.only(top: 4, right: _keyInset, bottom: 10),
          child: _blocked(study),
        ),
        LessonPhase.ready when widget.finished => Row(
          children: [
            Expanded(
              child: Align(
                alignment: widget.canvas == null
                    ? AlignmentDirectional.centerEnd
                    : Alignment.center,
                child: LessonKey(
                  onPressed: _leave,
                  label: 'Finish lesson',
                  icon: Icons.check_rounded,
                  tone: KeyTone.accent,
                ),
              ),
            ),
          ],
        ),
        LessonPhase.ready ||
        LessonPhase.sending ||
        LessonPhase.connecting ||
        LessonPhase.writing ||
        LessonPhase.interrupted => _composer(study, compact),
      },
    ],
  );

  String get _status => switch (widget.phase) {
    LessonPhase.sending => 'Sending…',
    LessonPhase.connecting => 'Opening your lesson…',
    _ when widget.stopping => 'Stopping…',
    _ => widget.activity ?? 'Tutor is writing…',
  };

  Widget _blocked(Study study) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      // A lesson can also stop after the answer was sent.
      if (widget.picture case final picture?)
        PictureTray(draft: picture, enabled: false),
      if (widget.material case final title?)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: AddedText(title),
        ),
      if (widget.draft.text.trim().isNotEmpty) ...[
        TextField(
          readOnly: true,
          controller: widget.draft,
          minLines: 1,
          maxLines: 2,
          style: TextStyle(
            fontFamily: Study.hand,
            fontSize: 18,
            color: study.lavender,
          ),
          decoration: InputDecoration(
            labelText: 'Not sent',
            labelStyle: TextStyle(color: study.muted),
            enabledBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: study.line, width: 1.5),
            ),
          ),
        ),
        const SizedBox(height: 12),
      ],
      LessonKey(
        onPressed: widget.leave,
        label: 'Choose a connection',
        tone: KeyTone.accent,
      ),
      if (_unsent) ...[
        const SizedBox(height: 8),
        Text(
          'Your draft will open in a new lesson.',
          style: TextStyle(color: study.muted, fontSize: 16),
        ),
      ],
    ],
  );

  Widget _composer(Study study, bool compact) {
    final first = widget.exchanges.isEmpty;
    final unit = widget.canvas == null ? null : current?.question?.unit;
    return ListenableBuilder(
      listenable: answering,
      builder: (context, field) => AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 200),
        padding: compact
            ? EdgeInsets.zero
            : const EdgeInsets.fromLTRB(17, 10, 10, 10),
        decoration: compact
            ? null
            : BoxDecoration(
                color: study.dark ? const Color(0xff211d39) : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: answering.hasFocus
                      ? study.lavender.withValues(alpha: .72)
                      : study.rim,
                ),
                boxShadow: [
                  if (answering.hasFocus)
                    BoxShadow(
                      color: study.lavender.withValues(alpha: .09),
                      blurRadius: 18,
                    ),
                ],
              ),
        child: field,
      ),
      child: VoiceRoom(child: _answerLine(study, compact, first, unit)),
    );
  }

  Widget _answerLine(Study study, bool compact, bool first, String? unit) {
    final picture = widget.picture;
    final narrow = MediaQuery.sizeOf(context).width < 620;
    final short = MediaQuery.sizeOf(context).height < 560;
    // Trouble with the connection stays readable above the words.
    final spoken = math.max(
      1,
      AnswerKeys.lines(context) - (widget.notice == null || !narrow ? 0 : 3),
    );
    final crowded =
        AnswerKeys.crowd(context, voice) ||
        // A phone has no room for the words between this many keys.
        ((picture != null || unit != null) &&
            voice.available &&
            MediaQuery.sizeOf(context).width < 480);
    final talking = voice.dictating;
    final attachable = _writable && !voice.handingOver;
    final field = Column(
      // The answer keeps its place and focus when the keys move below it.
      key: _line,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (picture != null)
          PictureTray(
            draft: picture,
            enabled: attachable,
            size: compact ? 52 : 72,
          ),
        _Waiting(
          title: widget.material,
          remove: attachable ? widget.dropMaterial : null,
        ),
        ShiftEnter(
          draft: widget.draft,
          enabled: _writable,
          child: PastePicture(
            draft: picture,
            enabled: attachable,
            child: FollowDictation(
              voice: voice,
              draft: widget.draft,
              builder: (scroll) => TextField(
                scrollController: scroll,
                controller: widget.draft,
                focusNode: answering,
                autofocus: hasKeys,
                // Panning the canvas or using a tool leaves the answer ready.
                onTapOutside: hasKeys ? (_) {} : null,
                onEditingComplete: hasKeys ? () {} : null,
                readOnly: !_writable,
                minLines: talking ? math.min(2, spoken) : 1,
                // A phone keeps the question in view above the keyboard.
                maxLines: AnswerKeys.roomy(voice)
                    ? spoken
                    : crowded || (compact && (narrow || short))
                    ? 2
                    : 5,
                // A plain text keyboard keeps its Send key on a field that
                // wraps. The multiline one replaces it with a line break.
                keyboardType: TextInputType.text,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                cursorColor: widget.canvas == null
                    ? study.lavender
                    : study.accent,
                style: TextStyle(
                  fontFamily: Study.hand,
                  fontSize: 19,
                  height: 1.35,
                  color: widget.canvas == null ? study.lavender : study.accent,
                ),
                decoration: InputDecoration(
                  isDense: true,
                  contentPadding: const EdgeInsets.fromLTRB(2, 10, 2, 12),
                  border: InputBorder.none,
                  hintMaxLines: talking ? math.min(3, spoken) : 1,
                  hintText: _working && !talking
                      ? _status
                      : AnswerKeys.hint(
                          voice,
                          first ? 'Your message' : 'Your answer',
                          lesson: true,
                        ),
                  // Always there: a suffix text waits for the focus.
                  suffixIcon: unit == null
                      ? null
                      : Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Text(
                            unit,
                            style: TextStyle(color: study.accent, fontSize: 17),
                          ),
                        ),
                  suffixIconConstraints: const BoxConstraints(),
                  hintStyle: TextStyle(
                    color: widget.canvas == null
                        ? study.muted
                        : const Color(0xffb5ceca),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (compact && widget.canvas == null)
          SizedBox(
            height: 5,
            child: PenStroke(color: study.lavender, width: 1.6),
          ),
      ],
    );
    final keys = [
      if (picture != null) ...[
        if (widget.drawing case final drawing? when !narrow)
          ListenableBuilder(
            listenable: picture,
            builder: (context, _) => picture.held || picture.reading
                ? const SizedBox.shrink()
                : TextButton.icon(
                    onPressed: attachable ? () => picture.take(drawing) : null,
                    style: TextButton.styleFrom(
                      foregroundColor: _voiceAccent(study),
                      minimumSize: const Size(48, 46),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    icon: Icon(drawing.icon, size: 21),
                    label: Text(drawing.label),
                  ),
          ),
        if (!talking)
          PictureButton(
            draft: picture,
            color: _voiceAccent(study),
            enabled: _writable,
            marked: narrow && widget.drawing != null,
            others: [
              if (widget.addMaterial case final add?)
                (
                  label: 'Text from Library',
                  icon: Icons.menu_book_outlined,
                  go: () {
                    voice.settle();
                    add();
                  },
                ),
            ],
          ),
      ],
      ListenableBuilder(
        listenable: Listenable.merge([widget.draft, picture]),
        builder: (context, _) {
          final canvas = widget.canvas != null;
          final ready =
              widget.phase == LessonPhase.ready && picture?.reading != true;
          final tooltip = first ? 'Send message' : 'Send answer';
          final send = ready && _unsent ? _send : null;
          return AnswerKeys(
            voice: voice,
            draft: widget.draft,
            invitation: 'Think aloud',
            accent: _voiceAccent(study),
            face: canvas ? study.accent : study.action,
            mark: canvas ? study.onAccent : study.onAction,
            empty: !_unsent,
            enabled: _writable,
            ready: ready,
            focus: answering,
            handOver: _handOver,
            busy: _busy(study),
            status: _working ? _status : '',
            send: canvas
                ? IconButton.filled(
                    tooltip: tooltip,
                    onPressed: send,
                    style: IconButton.styleFrom(
                      minimumSize: const Size.square(46),
                      backgroundColor: study.accent,
                      foregroundColor: study.onAccent,
                      disabledBackgroundColor: study.accent.withValues(
                        alpha: .1,
                      ),
                      disabledForegroundColor: study.accent.withValues(
                        alpha: .6,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    icon: const Icon(Icons.arrow_upward_rounded),
                  )
                : LessonKey(
                    tooltip: tooltip,
                    onPressed: send,
                    icon: Icons.arrow_upward_rounded,
                    tone: KeyTone.accent,
                  ),
          );
        },
      ),
    ];
    if (crowded) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          field,
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              ...keys.take(keys.length - 1),
              Flexible(child: keys.last),
            ],
          ),
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(child: field),
        const SizedBox(width: 14),
        ...keys,
      ],
    );
  }

  /// What stands in for sending while the tutor is at work.
  Widget? _busy(Study study) {
    if (!_working) return null;
    final writing = widget.phase == LessonPhase.writing;
    if (writing && (widget.stop != null || widget.stopping)) {
      return StopKey(
        stop: widget.stopping
            ? null
            : () {
                voice.waive();
                widget.stop!();
              },
        color: _voiceAccent(study),
        status: _status,
      );
    }
    return _WorkingKey(
      _status,
      color: _voiceAccent(study),
      onPage: writing && latest != null && latest!.reply.isEmpty,
    );
  }

  /// Continues the answer with a key pressed while the canvas had the focus.
  void _type(String text) {
    final value = widget.draft.value;
    final at = value.selection.isValid
        ? value.selection
        : TextSelection.collapsed(offset: value.text.length);
    widget.draft.value = value
        .copyWith(selection: at)
        .replaced(at, text)
        .copyWith(composing: TextRange.empty);
    answering.requestFocus();
  }
}

/// Takes the place of Send until the tutor is done. The pencil is here,
/// unless it is on the page where the reply will start.
class _WorkingKey extends StatelessWidget {
  const _WorkingKey(this.status, {required this.onPage, required this.color});
  final String status;
  final bool onPage;
  final Color color;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: status,
    excludeFromSemantics: true,
    child: Semantics(
      container: true,
      liveRegion: true,
      label: status,
      child: SizedBox.square(
        dimension: 46,
        child: Center(
          child: onPage
              ? Icon(Icons.more_horiz_rounded, color: color)
              : const WritingPencil(width: 44),
        ),
      ),
    ),
  );
}

/// The Library text that goes along with the answer, while there is one.
class _Waiting extends StatelessWidget {
  const _Waiting({required this.title, required this.remove});
  final String? title;
  final VoidCallback? remove;

  @override
  Widget build(BuildContext context) {
    final slip = switch (title) {
      null => null,
      final title => Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 8),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          heightFactor: 1,
          child: AddedText(title, waiting: true, remove: remove),
        ),
      ),
    };
    return _Unfold(child: slip);
  }
}

/// Makes room above the answer line for something that comes or goes.
class _Unfold extends StatelessWidget {
  const _Unfold({required this.child});
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final part = child ?? const SizedBox(width: double.infinity);
    return MediaQuery.disableAnimationsOf(context)
        ? part
        : AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.bottomCenter,
            child: part,
          );
  }
}
