import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'conversation.dart';
import 'connection.dart';
import 'copyable.dart';
import 'home_navigation.dart';
import 'tutor_reply.dart';
import 'home_palette.dart';
import 'keys.dart';
import 'lesson_illustration.dart';
import 'observatory.dart';
import 'passage.dart';
import 'picture.dart';
import 'stop_key.dart';
import 'study.dart';
import 'voice.dart';
import 'voice_controls.dart';

/// Shown only when several connections are usable and none is selected.
class TutorChoice extends StatelessWidget {
  const TutorChoice({
    required this.options,
    required this.choose,
    required this.settings,
    this.error,
    super.key,
  });
  final Map<String, String> options;
  final ValueChanged<String>? choose;
  final VoidCallback? settings;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final s = Study.of(context);
    return Scaffold(
      body: TutorSky(
        reading: false,
        child: LayoutBuilder(
          builder: (context, box) {
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          if (box.maxWidth > 460)
                            const Wordmark()
                          else
                            const FoldedBird(),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: settings,
                            icon: const Icon(Icons.settings_outlined),
                            label: const Text('Connections'),
                          ),
                        ],
                      ),
                      SizedBox(height: box.maxHeight * .11),
                      TutorBird(size: box.maxHeight > 620 ? 106 : 72),
                      const SizedBox(height: 18),
                      Text(
                        'Which connection should we use?',
                        textAlign: TextAlign.center,
                        style: s.title(box.maxWidth > 650 ? 40 : 30),
                      ),
                      const SizedBox(height: 14),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 470),
                        child: Text(
                          'Your tutor’s greeting, replies and lessons use the connection you select. You can change it in Connections.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: s.ink,
                            fontSize: 17,
                            height: 1.4,
                          ),
                        ),
                      ),
                      if (error != null)
                        Semantics(liveRegion: true, child: Text(error!)),
                      const SizedBox(height: 24),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        alignment: WrapAlignment.center,
                        children: [
                          for (final option in options.entries)
                            FilledButton(
                              onPressed: choose == null
                                  ? null
                                  : () => choose!(option.key),
                              child: Text(option.value),
                            ),
                        ],
                      ),
                      const SizedBox(height: 42),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// A lesson to pick up again. [open] is null while something else is busy.
typedef Unfinished = ({String title, VoidCallback? open, bool opening});

class HomeStage extends StatefulWidget {
  const HomeStage({
    super.key,
    required this.payment,
    required this.turns,
    required this.draft,
    required this.proposal,
    required this.send,
    required this.start,
    required this.connections,
    this.history,
    this.memory,
    this.library,
    this.attach,
    this.picture,
    this.balance,
    this.options = const {},
    this.switchTo,
    this.notice,
    this.retry,
    this.manual,
    this.choose,
    this.stop,
    this.stopping = false,
    this.sending = false,
    this.writing = false,
    this.starting = false,
    this.retryStart = false,
    this.retryReply = false,
    this.resume,
    this.spoken,
  });

  final String payment;

  /// Holds what was said for the draft, for the tutor to hear.
  final SpokenAnswer? spoken;
  final Future<Trial?> Function()? balance;
  final Map<String, String> options;
  final ValueChanged<String>? switchTo;
  final VoidCallback? attach;

  /// The picture that goes with the draft. Without it none can be added.
  final PictureDraft? picture;
  final List<Turn> turns;
  final TextEditingController draft;
  final Proposal? proposal;
  final ValueChanged<String>? send;
  final VoidCallback? start,
      history,
      memory,
      library,
      connections,
      retry,
      manual,
      choose;
  final String? notice;
  final bool writing, retryStart, retryReply;

  /// Stops the reply being written. It takes the place of Send.
  final VoidCallback? stop;

  /// The learner pressed Stop and the tutor has not stopped yet.
  final bool stopping;

  /// The message is on its way, so the draft stays as it was sent.
  final bool sending;

  /// The lesson of [proposal] is being opened.
  final bool starting;

  /// The lesson the learner was last in.
  final Unfinished? resume;

  @override
  State<HomeStage> createState() => _HomeStageState();
}

class _HomeStageState extends State<HomeStage>
    with SingleTickerProviderStateMixin {
  final scroll = ScrollController();
  late final _following = _ChatPhysics(() => widget.turns.length > 1);
  final _page = GlobalKey();
  final _perch = GlobalKey();
  late final _flight = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 630),
    value: 1,
  );
  double _birdY = 0;
  double _travel = 0;
  double _pageHeight = 0;
  bool _depart = false;
  double _reserved = 0;
  bool _measuring = false;
  bool _wasCovered = false;
  late final _voice = VoiceController(null, widget.spoken)
    ..addListener(_speechChanged);
  late final _lifecycle = AppLifecycleListener(
    onInactive: _voice.loseFocus,
    onHide: _voice.hide,
  );

  final _writing = FocusNode(debugLabel: 'reply');
  final _line = GlobalKey();

  void _speechChanged() => setState(() {});

  /// Sending waits until dictation has stopped and can be checked.
  ValueChanged<String>? get _send {
    final send = widget.send;
    if (send == null || _voice.dictating || widget.picture?.reading == true) {
      return null;
    }
    return (text) {
      _voice
        ..silence()
        ..dismiss()
        ..sent(widget.turns.lastOrNull?.order);
      send(text);
    };
  }

  /// Whether the learner is here, with the app in front.
  bool get _present =>
      TickerMode.valuesOf(context).enabled &&
      ModalRoute.isCurrentOf(context) != false &&
      switch (WidgetsBinding.instance.lifecycleState) {
        null || AppLifecycleState.resumed || AppLifecycleState.inactive => true,
        _ => false,
      };

  bool get _unsent =>
      widget.draft.text.trim().isNotEmpty || widget.picture?.held == true;

  /// Sends the last words too, unless the conversation has moved on without
  /// them. Then they stay in the message.
  VoidCallback get _handOver {
    final answered = widget.turns.lastOrNull?.order;
    return () {
      if (widget.turns.lastOrNull?.order == answered) {
        _send?.call(widget.draft.text);
      }
    };
  }

  /// Whether the tutor can take spoken words now.
  bool get _talkable => widget.send != null && widget.picture?.reading != true;

  /// Everything the next message is made of.
  Listenable get _answer => Listenable.merge([widget.draft, widget.picture]);

  /// Ends speech before [go] covers or replaces this screen.
  VoidCallback? _away(VoidCallback? go) => go == null
      ? null
      : () {
          _voice.settle();
          go();
        };

  double get _altitude =>
      _birdY - _travel * (1 - Curves.easeInOut.transform(_flight.value));

  @override
  void initState() {
    super.initState();
    _lifecycle;
    // Returning from the Notebook can mount a full transcript at once.
    if (widget.turns.length > 1) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && scroll.hasClients && scroll.position.extentAfter > 0) {
          scroll.jumpTo(scroll.position.maxScrollExtent);
        }
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A page, menu or question now covers this screen, which stays mounted.
    if (!TickerMode.valuesOf(context).enabled ||
        ModalRoute.isCurrentOf(context) == false) {
      _voice.settle();
      _wasCovered = true;
    } else if (_wasCovered) {
      // Back from the Notebook or a menu, ready to type.
      _wasCovered = false;
      if (hasKeys) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _writing.requestFocus();
        });
      }
    }
  }

  // The bird and the text share the same scrolling surface. Measure the
  // next reply in that surface, independent of scrolling or window origin.
  void _locateBird() {
    if (_measuring) return;
    _measuring = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measuring = false;
      if (!mounted) return;
      final anchor = _perch.currentContext?.findRenderObject() as RenderBox?;
      final page = _page.currentContext?.findRenderObject() as RenderBox?;
      if (anchor == null || page == null || !anchor.hasSize) return;
      final y = anchor.localToGlobal(Offset.zero, ancestor: page).dy;
      _pageHeight = page.size.height;
      final depart = _depart && !MediaQuery.disableAnimationsOf(context);
      _depart = false;
      if (!y.isFinite || y == _birdY) return;
      // Only a new turn triggers a flight. Wrapping text and expanding
      // earlier details should carry the bird along with its own line.
      _travel = depart ? y - _altitude : 0;
      _birdY = y;
      if (depart) {
        _flight.forward(from: 0);
      } else {
        _flight.value = 1;
      }
    });
  }

  @override
  void didUpdateWidget(HomeStage old) {
    super.didUpdateWidget(old);
    // Keep the space of the outgoing plan while its replacement is
    // pending. Collapsing it first would move every line down and back up.
    final last = widget.turns.lastOrNull;
    final sending = last?.speaker == Speaker.learner;
    if (widget.turns.length > old.turns.length && old.turns.isNotEmpty) {
      _depart = true;
    }
    if (widget.draft != old.draft) _voice.changeDraft();
    if (_voice.reading &&
        (last?.text != old.turns.lastOrNull?.text ||
            last?.order != old.turns.lastOrNull?.order)) {
      _voice.silence();
    }
    if (last?.speaker == Speaker.tutor &&
        !last!.streaming &&
        !widget.writing &&
        last.text.isNotEmpty) {
      _voice.replied(
        last.order,
        spokenReply(last.text, aloud: true),
        here: _present,
      );
    }
    if (old.proposal != null &&
        widget.proposal == null &&
        (widget.writing || sending || last?.streaming == true)) {
      _reserved = _pageHeight;
    }
    if (widget.proposal != null ||
        (!widget.writing &&
            last?.streaming != true &&
            (!sending || widget.notice != null))) {
      _reserved = 0;
    }
    if (!sending ||
        last == old.turns.lastOrNull ||
        !scroll.hasClients ||
        scroll.position.extentAfter < 2) {
      return;
    }
    // Explicitly sending while reading history returns to the live edge.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !scroll.hasClients) return;
      final end = scroll.position.maxScrollExtent;
      if (MediaQuery.disableAnimationsOf(context)) {
        scroll.jumpTo(end);
      } else {
        scroll.animateTo(
          end,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOutCubic,
        );
      }
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _voice.dispose();
    _writing.dispose();
    _flight.dispose();
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Study.of(context);
    final still = MediaQuery.disableAnimationsOf(context);
    final opening = widget.turns.length <= 1;
    _locateBird();
    return Theme(
      data: s.onSky(Theme.of(context)),
      child: Scaffold(
        body: TutorSky(
          reading: !opening,
          drift: true,
          child: LayoutBuilder(
            builder: (context, box) {
              final compact = box.maxHeight < 460;
              final wide = box.maxWidth >= 680;
              final gutter = wide ? 88.0 : 0.0;
              final inset = wide ? 36.0 : 14.0;
              final navigation = HomeNavigation(
                width: box.maxWidth,
                payment: widget.payment,
                history: _away(widget.history),
                library: _away(widget.library),
                memory: _away(widget.memory),
                manage: _away(widget.connections),
                balance: widget.balance,
                options: widget.options,
                switchTo: switch (widget.switchTo) {
                  null => null,
                  final go => (provider) {
                    _voice.settle();
                    go(provider);
                  },
                },
              );
              return Padding(
                padding: EdgeInsets.symmetric(horizontal: inset),
                child: Column(
                  children: [
                    if (box.maxHeight > 240)
                      Padding(
                        padding: EdgeInsets.symmetric(
                          vertical: compact ? 0 : 9,
                        ),
                        child: navigation,
                      ),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, space) {
                          final top = opening
                              // What the tutor proposes needs more room than
                              // a greeting, or it starts under the composer.
                              ? ((space.maxHeight -
                                            (widget.proposal == null
                                                ? 240
                                                : wide
                                                ? 440
                                                : 520)) *
                                        .42)
                                    .clamp(20.0, 260.0)
                              : ((space.maxHeight - 630) * .28).clamp(
                                  20.0,
                                  100.0,
                                );
                          return ShaderMask(
                            blendMode: BlendMode.dstIn,
                            shaderCallback: (rect) {
                              final edge = (18 / rect.height).clamp(0.0, .3);
                              return LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: const [
                                  Colors.transparent,
                                  Colors.white,
                                  Colors.white,
                                  Colors.transparent,
                                ],
                                stops: [0, edge, 1 - edge, 1],
                              ).createShader(rect);
                            },
                            child: SingleChildScrollView(
                              controller: scroll,
                              physics: _following,
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,
                              child: Center(
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxWidth: 660 + gutter,
                                  ),
                                  child: AnimatedPadding(
                                    duration: still
                                        ? Duration.zero
                                        : const Duration(milliseconds: 570),
                                    curve: Curves.easeInOut,
                                    padding: EdgeInsets.only(
                                      top: top,
                                      bottom: 18,
                                    ),
                                    child: _conversation(s, gutter, still),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    if (!widget.retryStart)
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: 660 + gutter),
                        child: Padding(
                          padding: EdgeInsets.only(left: gutter),
                          child: Column(
                            children: [
                              if (widget.resume case final lesson?
                                  when box.maxHeight > 480)
                                _Resume(lesson, open: _away(lesson.open)),
                              // Large text over a keyboard can ask for more room
                              // than there is.
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxHeight: math.max(
                                    96,
                                    box.maxHeight -
                                        (box.maxHeight > 240 ? 76 : 0),
                                  ),
                                ),
                                child: SingleChildScrollView(
                                  primary: false,
                                  reverse: true,
                                  child: _composer(s, compact),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _conversation(Study s, double gutter, bool still) {
    final wide = gutter > 0;
    final expecting = widget.turns.lastOrNull?.speaker != Speaker.tutor;
    final page = NotificationListener<SizeChangedLayoutNotification>(
      onNotification: (_) {
        _locateBird();
        return false;
      },
      child: SizeChangedLayoutNotifier(
        child: ConstrainedBox(
          key: _page,
          constraints: BoxConstraints(minHeight: _reserved),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, turn) in widget.turns.indexed)
                _turn(s, turn, i == widget.turns.length - 1, wide, gutter),
              if (expecting) SizedBox.shrink(key: _perch),
              _footer(s, expecting, wide, gutter),
            ],
          ),
        ),
      ),
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (still)
          page
        else
          AnimatedSize(
            duration: const Duration(milliseconds: 520),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            clipBehavior: Clip.none,
            child: page,
          ),
        _companion(wide, still),
      ],
    );
  }

  /// A lost connection under a conversation comes back by itself, so it asks
  /// for nothing. Without a conversation there is nothing else to do.
  bool get _drifting =>
      widget.retry != null &&
      !widget.retryStart &&
      !widget.retryReply &&
      widget.turns.isNotEmpty;

  Widget _footer(Study s, bool expecting, bool wide, double gutter) => Padding(
    padding: EdgeInsets.only(left: expecting && !wide ? 48 : gutter),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.writing && expecting)
          const SizedBox(height: 46, child: _Thinking()),
        if (widget.notice case final notice?)
          Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                children: [
                  Text(notice, style: TextStyle(color: s.muted, fontSize: 16)),
                  if (_drifting)
                    TextButton(
                      onPressed: _away(widget.retry),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        alignment: Alignment.centerLeft,
                      ),
                      child: const Text('Reconnect'),
                    ),
                ],
              ),
            ),
          ),
        if (widget.retry != null && !(_drifting && widget.notice != null))
          _hug(
            wide,
            FilledButton(
              onPressed: _away(widget.retry),
              child: Text(
                widget.retryStart
                    ? 'Try again'
                    : widget.retryReply
                    ? 'Try again'
                    : 'Reconnect',
              ),
            ),
          ),
        if (_away(widget.choose) case final choose?)
          _hug(
            wide,
            FilledButton(
              onPressed: choose,
              child: const Text('Manage connections'),
            ),
          ),
        if (widget.manual != null && !_drifting)
          _hug(
            wide,
            TextButton(
              onPressed: _away(widget.manual),
              child: const Text('Start without a plan'),
            ),
          ),
        if (widget.proposal case final plan?)
          _Arrival(
            key: ValueKey(plan.id ?? plan.pick.title),
            plan: true,
            child: _plan(s, plan),
          ),
      ],
    ),
  );

  /// A button spans a phone. With more room it is as wide as its words.
  Widget _hug(bool wide, Widget button) => wide
      ? Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: button,
          ),
        )
      : button;

  Widget _companion(bool wide, bool still) => Positioned(
    top: 0,
    left: wide ? 4 : 0,
    child: IgnorePointer(
      child: AnimatedBuilder(
        animation: _flight,
        child: TutorBird(size: wide ? 62 : 36),
        builder: (_, child) {
          final t = still ? 1.0 : _flight.value;
          final arc = .5 - .5 * math.cos(2 * math.pi * t);
          return Transform.translate(
            offset: Offset(-arc * (wide ? 10 : 4), still ? _birdY : _altitude),
            child: Transform.rotate(
              angle: arc * .17 * _travel.sign,
              child: child,
            ),
          );
        },
      ),
    ),
  );

  Widget _turn(Study s, Turn turn, bool latest, bool wide, double gutter) {
    final mine = turn.speaker == Speaker.learner;
    final id = ValueKey((turn.speaker, turn.order, turn.step));
    final body = mine
        ? Align(
            alignment: Alignment.centerRight,
            child: Container(
              margin: const EdgeInsets.only(left: 30),
              padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 12),
              decoration: BoxDecoration(
                color: s.dark
                    ? const Color(0xff514570)
                    : const Color(0xfff0e6fc),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                  bottomLeft: Radius.circular(20),
                  bottomRight: Radius.circular(5),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (turn.picture case final shown?)
                    Padding(
                      padding: EdgeInsets.only(
                        top: 5,
                        bottom: turn.text.isEmpty ? 5 : 10,
                      ),
                      child: LearnerPicture(shown, width: 208, height: 156),
                    ),
                  if (turn.text.isNotEmpty)
                    Text(
                      turn.text,
                      style: TextStyle(
                        color: s.ink,
                        fontSize: 17,
                        height: 1.35,
                      ),
                    ),
                ],
              ),
            ),
          )
        : ListenableBuilder(
            listenable: _answer,
            builder: (context, _) => TutorReply(
              text: turn.text,
              streaming: turn.streaming,
              latest: latest,
              send: _unsent ? null : _send,
            ),
          );
    return Padding(
      key: id,
      padding: EdgeInsets.only(
        left: wide
            ? gutter
            : mine
            ? 0
            : 48,
        bottom: 18,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (latest && !mine) SizedBox.shrink(key: _perch),
          Copyable(
            text: () => mine ? turn.text : spokenReply(turn.text),
            child: mine ? _Arrival(child: body) : body,
          ),
          if (latest &&
              !mine &&
              !turn.streaming &&
              !widget.retryStart &&
              _voice.available)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: ReadAloudButton(
                voice: _voice,
                text: spokenReply(turn.text, aloud: true),
                accent: s.lavender,
              ),
            ),
        ],
      ),
    );
  }

  Widget _plan(Study s, Proposal plan) {
    return ListenableBuilder(
      listenable: _answer,
      builder: (context, _) {
        final send = _send;
        final canSuggest = send != null && !_unsent;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, box) {
                final illustrated =
                    box.maxWidth >= 500 &&
                    MediaQuery.textScalerOf(context).scale(16) <= 21;
                return Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: s.dark
                          ? const [Color(0xff383054), Color(0xff4c4073)]
                          : const [Color(0xfffffbf4), Color(0xfff2e7fb)],
                    ),
                    border: Border.all(color: s.rim),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Stack(
                    alignment: Alignment.centerRight,
                    children: [
                      if (illustrated)
                        Positioned(
                          right: 12,
                          width: box.maxWidth * .30,
                          height: box.maxWidth * .24,
                          child: LessonIllustration(dark: s.dark),
                        ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          24,
                          22,
                          illustrated ? box.maxWidth * .32 : 20,
                          20,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(plan.pick.title, style: s.title(26)),
                            const SizedBox(height: 7),
                            Text(
                              plan.pick.why,
                              style: TextStyle(
                                color: s.ink,
                                fontSize: 17,
                                height: 1.35,
                              ),
                            ),
                            if (plan.scope case final scope?)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  scope,
                                  style: TextStyle(
                                    color: s.muted,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 16,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                if (plan.id != null)
                                  FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      foregroundColor: s.onAction,
                                      backgroundColor: s.action,
                                      disabledForegroundColor: widget.starting
                                          ? s.onAction
                                          : s.muted,
                                      disabledBackgroundColor: widget.starting
                                          ? s.action.withValues(alpha: .78)
                                          : s.action.withValues(alpha: .12),
                                      padding: const EdgeInsets.fromLTRB(
                                        17,
                                        0,
                                        22,
                                        0,
                                      ),
                                      minimumSize: const Size(48, 44),
                                    ),
                                    label: Text(
                                      widget.starting
                                          ? 'Opening your lesson…'
                                          : 'Start',
                                    ),
                                    icon: widget.starting
                                        ? null
                                        : const Icon(
                                            Icons.play_arrow_rounded,
                                            size: 22,
                                          ),
                                    onPressed: switch (_away(widget.start)) {
                                      null => null,
                                      final start => () {
                                        SettingOff.at(context);
                                        start();
                                      },
                                    },
                                  ),
                                if (plan.minutes case final duration?)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.schedule_rounded,
                                        size: 17,
                                        color: s.muted,
                                      ),
                                      const SizedBox(width: 5),
                                      Flexible(
                                        child: Text(
                                          '${duration.toString().replaceFirst(RegExp(r'\.0$'), '')} min',
                                          style: TextStyle(
                                            color: s.muted,
                                            fontSize: 15,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                if (plan.id != null && (plan.minutes ?? 0) > 5)
                                  OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: s.action,
                                      side: BorderSide(color: s.rim),
                                      minimumSize: const Size(48, 44),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                      ),
                                      textStyle: const TextStyle(
                                        fontFamily: Study.reading,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                    ),
                                    onPressed: canSuggest
                                        ? () => send(
                                            'Can we do this in 5 minutes?',
                                          )
                                        : null,
                                    child: const Text('Make it 5 minutes'),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            if (plan.alternatives.isNotEmpty) const SizedBox(height: 14),
            for (final other in plan.alternatives)
              TextButton(
                style: TextButton.styleFrom(
                  alignment: Alignment.centerLeft,
                  foregroundColor: s.action,
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 6,
                  ),
                ),
                onPressed: canSuggest
                    ? () => send('Suggest a lesson about ${other.title}.')
                    : null,
                child: Row(
                  children: [
                    const Icon(Icons.alt_route_rounded, size: 22),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          text: other.title,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                          children: [
                            TextSpan(
                              text: '\n${other.why}',
                              style: TextStyle(
                                fontSize: 15,
                                height: 1.35,
                                color: s.muted,
                                fontWeight: FontWeight.normal,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _composer(Study s, bool compact) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 700),
      margin: EdgeInsets.only(top: 6, bottom: compact ? 4 : 30),
      padding: EdgeInsets.fromLTRB(
        6,
        compact ? 3 : 7,
        compact ? 5 : 8,
        compact ? 3 : 7,
      ),
      decoration: BoxDecoration(
        color: s.panel,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: s.rim),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: s.dark ? .18 : .08),
            blurRadius: 26,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: VoiceRoom(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            VoiceStatus(
              voice: _voice,
              accent: s.lavender,
              maxHeight: compact ? VoiceStatus.minHeight : 108,
            ),
            if (widget.picture case final picture?)
              PictureTray(
                draft: picture,
                enabled: !widget.sending && !_voice.handingOver,
                size: compact ? 52 : 72,
                padding: const EdgeInsets.fromLTRB(10, 5, 10, 8),
              ),
            ListenableBuilder(
              listenable: _answer,
              builder: (context, _) => _answerLine(s, compact, _send),
            ),
          ],
        ),
      ),
    );
  }

  Widget _answerLine(Study s, bool compact, ValueChanged<String>? send) {
    final crowded = AnswerKeys.crowd(context, _voice);
    final talking = _voice.dictating;
    final spoken = AnswerKeys.lines(context);
    final material = _away(widget.attach ?? widget.library);
    Widget clip(VoidCallback? go, String message) => Tooltip(
      message: message,
      waitDuration: const Duration(milliseconds: 650),
      preferBelow: false,
      decoration: BoxDecoration(
        color: s.panel,
        border: Border.all(color: s.rim),
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      textStyle: TextStyle(
        fontFamily: Study.reading,
        fontSize: 14,
        color: s.ink,
      ),
      child: IconButton(
        onPressed: go,
        icon: Transform.rotate(
          angle: .63,
          child: Icon(Icons.attach_file_rounded, color: s.secondary, size: 22),
        ),
      ),
    );
    final attach = switch (widget.picture) {
      null => clip(material, 'Choose a file, paste text or open Library'),
      final picture => PictureMenu(
        draft: picture,
        others: [
          (
            label: 'Text from Library',
            icon: Icons.menu_book_rounded,
            go: material,
          ),
        ],
        builder: (context, open) => clip(open, 'Add a picture or text'),
      ),
    };
    final field = ShiftEnter(
      // The answer keeps its place and focus when the keys move below it.
      key: _line,
      enabled: !widget.sending,
      draft: widget.draft,
      child: PastePicture(
        draft: widget.picture,
        enabled: !widget.sending && !_voice.handingOver,
        child: FollowDictation(
          voice: _voice,
          draft: widget.draft,
          builder: (scroll) => TextField(
            scrollController: scroll,
            controller: widget.draft,
            focusNode: _writing,
            autofocus: hasKeys,
            readOnly: widget.sending,
            // Sending, reading back or using a menu leaves the line ready.
            onTapOutside: hasKeys ? (_) {} : null,
            onEditingComplete: hasKeys ? () {} : null,
            minLines: talking ? math.min(2, spoken) : 1,
            maxLines: AnswerKeys.roomy(_voice)
                ? spoken
                : compact
                ? 1
                : crowded
                ? 2
                : 3,
            textInputAction: TextInputAction.send,
            onSubmitted: !_voice.dictating
                ? send
                : (_) {
                    if (_talkable) _voice.handOver(_handOver);
                  },
            style: TextStyle(color: s.ink, fontSize: 17),
            decoration: InputDecoration.collapsed(
              hintText: AnswerKeys.hint(_voice, 'Write a message…'),
              hintMaxLines: talking ? math.min(3, spoken) : 1,
              hintStyle: TextStyle(color: s.secondary),
            ),
          ),
        ),
      ),
    );
    final stop = widget.stop != null || widget.stopping
        ? StopKey(
            stop: widget.stopping
                ? null
                : () {
                    _voice.waive();
                    widget.stop!();
                  },
            color: s.action,
            status: widget.stopping ? 'Stopping…' : 'Tutor is writing…',
          )
        : null;
    final steady = _SteadyKey(
      stop: stop,
      send: Builder(
        builder: (context) => FilledButton(
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 15),
            minimumSize: const Size(44, 44),
            foregroundColor: s.onAction,
            backgroundColor: s.action,
            disabledForegroundColor: s.secondary.withValues(alpha: .62),
            disabledBackgroundColor: s.action.withValues(alpha: .1),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          onPressed: send == null || !_unsent
              ? null
              : () => send(widget.draft.text),
          child:
              MediaQuery.textScalerOf(context).scale(16) > 23 ||
                  MediaQuery.sizeOf(context).width <
                      (_voice.available ? 480 : 400)
              ? Icon(
                  widget.sending
                      ? Icons.more_horiz_rounded
                      : Icons.arrow_upward_rounded,
                  semanticLabel: widget.sending ? 'Sending…' : 'Send',
                )
              // As wide as the longest, so the line never moves.
              : IndexedStack(
                  alignment: Alignment.center,
                  index: widget.sending ? 1 : 0,
                  children: const [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Send'),
                        SizedBox(width: 6),
                        Icon(Icons.arrow_upward_rounded, size: 18),
                      ],
                    ),
                    Text('Sending…'),
                  ],
                ),
        ),
      ),
    );
    final keys = AnswerKeys(
      voice: _voice,
      draft: widget.draft,
      invitation: 'Talk to the tutor',
      accent: s.lavender,
      face: s.action,
      mark: s.onAction,
      empty: !_unsent,
      enabled: !widget.sending,
      ready: _talkable,
      focus: _writing,
      handOver: _handOver,
      busy: _voice.available ? stop : null,
      send: steady,
    );
    if (crowded) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 4, 4, 4),
            child: field,
          ),
          Row(
            children: [
              if (!talking || MediaQuery.sizeOf(context).width >= 480) attach,
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: keys,
                ),
              ),
            ],
          ),
        ],
      );
    }
    return Row(
      children: [
        attach,
        const SizedBox(width: 4),
        Expanded(child: field),
        const SizedBox(width: 6),
        keys,
      ],
    );
  }
}

/// Send, or Stop in its place. Both take the room of Send, so what the learner
/// is writing stays where it is.
class _SteadyKey extends StatelessWidget {
  const _SteadyKey({required this.send, required this.stop});
  final Widget send;
  final Widget? stop;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: [
      Visibility(
        visible: stop == null,
        maintainSize: true,
        maintainAnimation: true,
        maintainState: true,
        child: send,
      ),
      ?stop,
    ],
  );
}

/// Track height changes during layout, including each frame of an
/// expanding disclosure or arriving card. Leave a reader in history alone.
///
/// A greeting stays at its start until there is a chat to [follow]. Other
/// physics for the greeting would replace the scroll position just when the
/// chat arrives, and a new position does not follow the first change.
class _ChatPhysics extends ScrollPhysics {
  const _ChatPhysics(this.follow, {super.parent});
  final bool Function() follow;
  @override
  _ChatPhysics applyTo(ScrollPhysics? ancestor) =>
      _ChatPhysics(follow, parent: buildParent(ancestor));

  @override
  double adjustPositionForNewDimensions({
    required ScrollMetrics oldPosition,
    required ScrollMetrics newPosition,
    required bool isScrolling,
    required double velocity,
  }) {
    if (follow() &&
        !isScrolling &&
        !oldPosition.outOfRange &&
        oldPosition.extentAfter < 1) {
      return newPosition.maxScrollExtent;
    }
    return super.adjustPositionForNewDimensions(
      oldPosition: oldPosition,
      newPosition: newPosition,
      isScrolling: isScrolling,
      velocity: velocity,
    );
  }
}

/// Quietly indicate a pending reply. Once streaming starts the words
/// themselves indicate progress.
class _Thinking extends StatefulWidget {
  const _Thinking();
  @override
  State<_Thinking> createState() => _ThinkingState();
}

class _ThinkingState extends State<_Thinking>
    with SingleTickerProviderStateMixin {
  late final pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1550),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      pulse.reset();
    } else if (!pulse.isAnimating) {
      pulse.repeat();
    }
  }

  @override
  void dispose() {
    pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Study.of(context);
    return Semantics(
      liveRegion: true,
      label: 'Tutor is writing…',
      child: SizedBox(
        height: 32,
        child: AnimatedBuilder(
          animation: pulse,
          builder: (context, _) => Row(
            children: [
              for (final delay in [0.0, .10, .20])
                Transform.translate(
                  offset: Offset(
                    0,
                    -3 *
                        Curves.easeInOut.transform(
                          (1 - ((pulse.value - delay - .24) / .24).abs()).clamp(
                            0,
                            1,
                          ),
                        ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.only(right: 5),
                    child: Icon(Icons.circle, size: 6, color: s.lavender),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A single arrival per turn or proposal. Stream updates keep the same key.
class _Arrival extends StatelessWidget {
  const _Arrival({super.key, required this.child, this.plan = false});
  final Widget child;
  final bool plan;
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: plan ? 420 : 330),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (context, t, content) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, (plan ? 8 : 4) * (1 - t)),
          child: Transform.scale(
            alignment: Alignment.topLeft,
            scale: plan ? .99 + .01 * t : 1,
            child: content,
          ),
        ),
      ),
    );
  }
}

/// One quiet line above the composer that leads back into the lesson.
class _Resume extends StatelessWidget {
  const _Resume(this.lesson, {required this.open});
  final Unfinished lesson;
  final VoidCallback? open;

  @override
  Widget build(BuildContext context) {
    final s = Study.of(context);
    return Semantics(
      button: true,
      enabled: open != null,
      label: 'Resume lesson, ${lesson.title}',
      onTap: open,
      excludeSemantics: true,
      child: TextButton(
        onPressed: open == null
            ? null
            : () {
                SettingOff.at(context);
                open!();
              },
        style: TextButton.styleFrom(
          foregroundColor: s.ink,
          disabledForegroundColor: s.muted,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: LayoutBuilder(
          builder: (context, box) {
            final title = Text(
              lesson.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16),
            );
            final action = Text(
              lesson.opening ? 'Opening your lesson…' : 'Resume lesson',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: open == null ? s.muted : s.action,
              ),
            );
            // Large text on a small phone puts the action below the title.
            final stacked =
                box.maxWidth < MediaQuery.textScalerOf(context).scale(270);
            return Row(
              children: [
                Icon(Icons.auto_stories_outlined, size: 20, color: s.secondary),
                const SizedBox(width: 12),
                Expanded(
                  child: stacked
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [title, action],
                        )
                      : title,
                ),
                if (!stacked) ...[const SizedBox(width: 14), action],
              ],
            );
          },
        ),
      ),
    );
  }
}
