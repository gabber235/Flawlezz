import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'composition/network/art.dart' show mat, cream, mint;
import 'lingering.dart';
import 'observatory.dart';
import 'voice.dart';
import 'voice_controls.dart';

/// A canvas is about to leave the lesson, perhaps after saving its work.
class CanvasLeaving extends Notification {
  final _waits = <Future<void>>[];

  /// Holds the canvas back until [task] is done, such as hearing the last words.
  void wait(Future<void> task) => _waits.add(task);

  /// Completes when nothing holds the canvas back any more.
  Future<void> get ready => Future.wait(_waits);
}

typedef CanvasBuilder = Widget Function(VoidCallback focusReply);

/// The scene owns the available space. The same text, gestures and reply
/// field are used on a phone and a desktop.
class LessonCanvas extends InheritedWidget {
  const LessonCanvas({
    super.key,
    required this.sent,
    required this.words,
    required this.title,
    required this.payment,
    required this.type,
    required this.notebook,
    required this.dismiss,
    required this.order,
    this.answered = false,
    this.wrapUp,
    this.keepGoing,
    required super.child,
  });

  /// What the learner sent, and the tutor's [words] about it.
  final Widget sent, words;
  final String title, payment;

  /// Adds a typed character to the answer and moves the focus there.
  final ValueChanged<String>? type;
  final VoidCallback? notebook;

  /// Starts the end of the lesson.
  final VoidCallback? wrapUp;

  /// Goes back to work from the end of the lesson. The board shows all the
  /// work from further away as long as this is set.
  final VoidCallback? keepGoing;
  final VoidCallback? dismiss;
  final int order;

  /// The tutor has begun to answer the turn at [order].
  final bool answered;

  static LessonCanvas? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LessonCanvas>();

  @override
  bool updateShouldNotify(LessonCanvas oldWidget) => true;
}

/// The bird moves the exchange on the same plane as the learner’s ink.
/// Scale the finished layout to keep line breaks stable through a pinch.
class CanvasWriting extends StatefulWidget {
  const CanvasWriting({
    super.key,
    required this.lesson,
    required this.height,
    required this.area,
    required this.zoom,
    required this.position,
    required this.move,
    required this.clear,
    this.drawn = false,
  });

  /// How far down the words can reach before they meet the drawing.
  final double clear;

  /// There is something under the words to cover once they get that far.
  final bool drawn;
  final LessonCanvas lesson;
  final Rect area;
  final double height, zoom;
  final Offset Function(Offset) position;
  final ValueChanged<Offset?> move;

  static bool _phone(Rect area) => area.width < 620;

  /// The bird, and the gap that keeps its sparks away from the words.
  static ({double bird, double gap}) _side(Rect area) =>
      _phone(area) ? (bird: 38, gap: 10) : (bird: 65, gap: 26);

  /// Keeps the end of a line clear of the scroll bar.
  static const _end = 10.0;

  /// The middle of the first line, before the learner moves anything. Where
  /// there is room the words stand right above the answer, with the bird in
  /// the margin.
  static Offset home(Rect area) {
    final (:bird, :gap) = _side(area);
    final spare = (area.width - widthIn(area)) / 2 - 24;
    return Offset(
      area.center.dx - math.min((bird + gap - _end) / 2, math.max(0, spare)),
      topIn(Size(area.width, area.bottom)),
    );
  }

  /// The space above the first line on a [board] of this size.
  static double topIn(Size board) => board.height < 480
      ? 6
      : board.width < 620
      ? 16
      : 30;

  static double widthIn(Rect area) {
    final (:bird, :gap) = _side(area);
    return math.min(
      area.width - (_phone(area) ? 20 : 80),
      bird + gap + CanvasScene.measure + _end,
    );
  }

  @override
  State<CanvasWriting> createState() => _CanvasWritingState();
}

class _CanvasWritingState extends State<CanvasWriting> {
  final scroll = ScrollController();
  bool more = false, tall = false;

  /// A new reply stays at its first line, because text comes in faster than
  /// anyone reads. It follows once the learner goes to the end.
  bool following = false;

  /// The page moves by itself, which says nothing about the reader.
  bool moving = false;

  void _jump(double to) {
    moving = true;
    scroll.jumpTo(to);
    moving = false;
  }

  @override
  void didUpdateWidget(CanvasWriting old) {
    super.didUpdateWidget(old);
    if (widget.lesson.order != old.lesson.order) following = false;
    if (widget.lesson.order != old.lesson.order &&
        scroll.hasClients &&
        scroll.offset != 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && scroll.hasClients) _jump(0);
      });
    } else if (widget.height < old.height &&
        scroll.hasClients &&
        // A keyboard takes much of the room at once, a longer answer a line.
        (widget.height < old.height - 60 || scroll.position.extentAfter < 1)) {
      // What to answer comes last, so that stays in view.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && scroll.hasClients) {
          _jump(scroll.position.maxScrollExtent);
        }
      });
    }
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  /// Lets a new turn come up into its place.
  Widget _arrive(String name, Widget part) {
    final still = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      key: ValueKey((widget.lesson.order, name)),
      tween: Tween(begin: still ? 1 : 0, end: 1),
      curve: Curves.easeOutCubic,
      duration: Duration(milliseconds: still ? 0 : 320),
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 7 * (1 - t)),
          child: child,
        ),
      ),
      child: part,
    );
  }

  @override
  Widget build(BuildContext context) {
    final phone = CanvasWriting._phone(widget.area);
    final (:bird, :gap) = CanvasWriting._side(widget.area);
    final width = CanvasWriting.widthIn(widget.area);
    final top = widget.position(CanvasWriting.home(widget.area));
    final height = math.max(widget.height, bird);
    final LessonCanvas(:sent, :words) = widget.lesson;
    final handle = MouseRegion(
      cursor: SystemMouseCursors.move,
      child: GestureDetector(
        key: const Key('move tutor writing'),
        behavior: HitTestBehavior.opaque,
        onPanUpdate: (event) => widget.move(event.delta),
        onDoubleTap: () => widget.move(null),
        child: LessonBird(size: bird),
      ),
    );
    final column = ConstrainedBox(
      constraints: BoxConstraints(maxHeight: widget.height),
      child: NotificationListener<ScrollMetricsNotification>(
        onNotification: (event) {
          if (event.depth == 0) {
            final beyond = event.metrics.maxScrollExtent;
            final words = event.metrics.viewportDimension + beyond;
            if ((beyond > 1, words > widget.clear + 1) != (more, tall)) {
              setState(() {
                more = beyond > 1;
                tall = words > widget.clear + 1;
              });
            }
            if (following && event.metrics.extentAfter > 0) {
              _jump(scroll.position.maxScrollExtent);
            }
          }
          return false;
        },
        child: NotificationListener<ScrollUpdateNotification>(
          onNotification: (event) {
            if (!moving && event.depth == 0 && event.scrollDelta != 0) {
              following =
                  event.metrics.extentBefore > 0 &&
                  event.metrics.extentAfter < 24;
            }
            return false;
          },
          child: Scrollbar(
            controller: scroll,
            thumbVisibility: more,
            child: SingleChildScrollView(
              controller: scroll,
              padding: const EdgeInsets.only(right: CanvasWriting._end),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: widget.drawn && tall
                      ? mat.withValues(alpha: .94)
                      : null,
                  borderRadius: BorderRadius.circular(18),
                ),
                // A narrow screen gives the tutor's words its full width. Only
                // what the learner sent stands beside the bird.
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (phone)
                      Row(
                        children: [
                          handle,
                          SizedBox(width: gap),
                          Expanded(child: _arrive('sent', sent)),
                        ],
                      )
                    else
                      _arrive('sent', sent),
                    if (phone) const SizedBox(height: 6),
                    _arrive('words', words),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return Stack(
      children: [
        Positioned(
          left: top.dx - width * widget.zoom / 2,
          top: top.dy,
          width: width * widget.zoom,
          height: height * widget.zoom,
          child: FittedBox(
            fit: BoxFit.fill,
            child: SizedBox(
              width: width,
              height: height,
              child: phone
                  ? Align(alignment: Alignment.topLeft, child: column)
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        handle,
                        SizedBox(width: gap),
                        Expanded(child: column),
                      ],
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

/// How much of the board's lower edge is covered. The drawing stays where it
/// is; the words and the tools over it make room.
class CanvasCover extends InheritedWidget {
  const CanvasCover({
    super.key,
    required this.reply,
    required this.keyboard,
    required super.child,
  });

  /// What the answer takes beyond the one line the board already leaves free.
  final double reply;
  final double keyboard;

  static CanvasCover? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CanvasCover>();

  @override
  bool updateShouldNotify(CanvasCover old) =>
      reply != old.reply || keyboard != old.keyboard;
}

/// One answer line on the lower edge of the board. The field is outside the
/// drawing shortcuts so a minus sign or a zero always reaches the learner.
class CanvasScene extends StatefulWidget {
  const CanvasScene({
    super.key,
    required this.board,
    required this.reply,
    required this.focus,
    required this.history,
    required this.closeHistory,
    required this.voice,
    this.wrapping = false,
    this.bare = false,
  });

  /// The widest an answer gets, and the words above it with it.
  static const measure = 720.0;

  /// The reply is a button of its own, with nothing to hold.
  final bool bare;

  /// Gives the reply room for the end of the lesson.
  final bool wrapping;
  final VoiceController voice;
  final Widget board, reply;
  final FocusNode focus;
  final Widget? history;
  final VoidCallback closeHistory;

  @override
  State<CanvasScene> createState() => _CanvasSceneState();
}

class _CanvasSceneState extends State<CanvasScene> {
  final _reply = GlobalKey();
  double _height = 0;

  @override
  void initState() {
    super.initState();
    _measure();
  }

  void _measure() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    final height = _reply.currentContext?.size?.height ?? 0;
    if (height != _height) setState(() => _height = height);
  });

  @override
  Widget build(BuildContext context) {
    final CanvasScene(
      :board,
      :reply,
      :focus,
      :history,
      :closeHistory,
      :voice,
      :wrapping,
      :bare,
    ) = widget;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return Scaffold(
      backgroundColor: mat,
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final short = box.maxHeight < 450;
            final base = short ? 56.0 : 76.0;
            final gap = short ? 2.0 : 10.0;
            // On a small phone the way out matters more than the drawings.
            final ending = box.maxHeight < 640 ? .64 : .5;
            return Stack(
              children: [
                AnimatedPositioned(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 460),
                  curve: Curves.easeInOutCubic,
                  left: 0,
                  right: 0,
                  top: 0,
                  bottom: wrapping ? box.maxHeight * (ending - .02) : base,
                  child: ListenableBuilder(
                    listenable: focus,
                    builder: (context, child) => CanvasCover(
                      reply: wrapping ? 0 : math.max(0, _height + gap - base),
                      keyboard: focus.hasFocus && !wrapping ? keyboard : 0,
                      child: child!,
                    ),
                    child: ExcludeFocus(
                      excluding: history != null,
                      child: board,
                    ),
                  ),
                ),
                ListenableBuilder(
                  listenable: focus,
                  builder: (context, _) => Positioned(
                    left: 12,
                    right: 12,
                    bottom: (focus.hasFocus ? keyboard : 0.0) + gap,
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: CanvasScene.measure,
                          maxHeight: VoicePinned.room(
                            voice,
                            math.max(
                              60,
                              (box.maxHeight - keyboard) *
                                  (wrapping ? ending : .44),
                            ),
                          ),
                        ),
                        child:
                            NotificationListener<SizeChangedLayoutNotification>(
                              onNotification: (_) {
                                _measure();
                                return true;
                              },
                              child: SizeChangedLayoutNotifier(
                                child: ExcludeFocus(
                                  key: _reply,
                                  excluding: history != null,
                                  child: Material(
                                    color: bare
                                        ? Colors.transparent
                                        : const Color(0xff10383d),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(20),
                                      side: bare
                                          ? BorderSide.none
                                          : BorderSide(
                                              color:
                                                  (focus.hasFocus
                                                          ? mint
                                                          : cream)
                                                      .withValues(
                                                        alpha: focus.hasFocus
                                                            ? .6
                                                            : .18,
                                                      ),
                                            ),
                                    ),
                                    child: VoicePinned(
                                      voice: voice,
                                      accent: mint,
                                      padding: const EdgeInsets.fromLTRB(
                                        7,
                                        2,
                                        6,
                                        0,
                                      ),
                                      child: wrapping
                                          ? Padding(
                                              padding:
                                                  const EdgeInsets.fromLTRB(
                                                    17,
                                                    16,
                                                    17,
                                                    14,
                                                  ),
                                              child: reply,
                                            )
                                          : SingleChildScrollView(
                                              reverse: true,
                                              padding:
                                                  const EdgeInsets.fromLTRB(
                                                    17,
                                                    5,
                                                    6,
                                                    5,
                                                  ),
                                              child: reply,
                                            ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: Lingering(
                    arrive: const Duration(milliseconds: 260),
                    leave: const Duration(milliseconds: 200),
                    child: history == null
                        ? null
                        : _Notebook(close: closeHistory, child: history),
                    builder: (context, amount, notebook) => notebook == null
                        ? const SizedBox.shrink()
                        : Stack(
                            fit: StackFit.expand,
                            children: [
                              IgnorePointer(
                                ignoring: history == null,
                                child: ModalBarrier(
                                  color: const Color(
                                    0xff0c2427,
                                  ).withValues(alpha: .6 * amount),
                                  semanticsLabel: 'Close notebook',
                                  onDismiss: closeHistory,
                                ),
                              ),
                              // It comes from its key in the corner.
                              Opacity(
                                opacity: amount,
                                child: Transform.scale(
                                  scale: .94 + .06 * amount,
                                  alignment: const Alignment(.6, -1),
                                  child: notebook,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Notebook extends StatelessWidget {
  const _Notebook({required this.close, required this.child});
  final VoidCallback close;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 540,
          maxHeight: box.maxHeight * .85,
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Stack(
            children: [
              child,
              Positioned(
                top: 6,
                right: 8,
                child: IconButton(
                  tooltip: 'Close notebook',
                  onPressed: close,
                  icon: const Icon(Icons.close_rounded),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
