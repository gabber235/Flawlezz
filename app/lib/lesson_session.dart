import 'dart:async';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart' show XFile;
import 'package:learner_ui/composition/network/book.dart';
import 'package:learner_ui/connection.dart';
import 'package:learner_ui/keys.dart';
import 'package:learner_ui/lesson.dart';
import 'package:learner_ui/lesson_wrap.dart';
import 'package:learner_ui/covered.dart';
import 'package:learner_ui/library.dart' show SavedSource;
import 'package:learner_ui/picture.dart';
import 'package:learner_ui/voice.dart';
import 'package:learner_ui/study.dart';
import 'package:material_ui/material_ui.dart';

import 'auth.dart';
import 'backoff.dart';
import 'file_drop.dart';
import 'kept_words.dart';
import 'lessons.dart';
import 'library.dart' show isSource;
import 'network_lesson.dart';
import 'picture.dart';
import 'scene_draft.dart';
import 'scene_session.dart';

/// What the learner had ready when a lesson could not take it.
typedef Unsent = ({String text, Uint8List? picture, SavedSource? material});

/// The learner's Library over the lesson, to pick a text that goes with their
/// next message.
typedef LibraryPicker =
    Widget Function({
      required ValueChanged<SavedSource> add,
      required VoidCallback back,
      required VoidCallback onExpired,
      required ValueChanged<Uint8List> showPage,
      List<XFile>? dropped,
    });

/// One authenticated lesson. Supply a threadId to resume without starting one.
class LessonSession extends StatefulWidget {
  const LessonSession({
    super.key,
    required this.lessons,
    required this.provider,
    required this.onLeave,
    required this.onStarted,
    this.threadId,
    this.title,
    this.opening,
    this.pictures,
    this.library,
    this.tutorFirst = false,
    this.scenes = configuredScenes,
    this.drafts,
    this.manage,
    this.keep,
  });

  final Future<void> Function(String threadId) onStarted;
  final Lessons lessons;
  final String provider;
  final String? threadId;

  /// What the lesson is about, for its heading.
  final String? title;

  /// Pre-fills the request. Only Send sends it, and starts a new lesson.
  final Unsent? opening;

  /// Takes what the learner had not sent when they left the lesson, or null
  /// when nothing was waiting, to give it back as [opening] when they return.
  final void Function(String threadId, Unsent? unsent)? keep;

  /// Where a picture can come from, on this device unless a test says so.
  final List<PictureSource>? pictures;

  /// Without it no text can be added.
  final LibraryPicker? library;
  final bool tutorFirst;

  /// Whether this lesson has a workbench. Without one nothing is fetched.
  final SceneMode scenes;

  /// Opens the connections over the lesson, which stays as it is.
  final VoidCallback? manage;

  /// Where this account's unsaved scenes survive a restart.
  final SceneDrafts? drafts;

  /// [finished] is true once the learner has called the lesson done.
  final void Function({
    required bool expired,
    required bool finished,
    Unsent? rejectedDraft,
  })
  onLeave;

  @override
  State<LessonSession> createState() => _LessonSessionState();
}

enum _Unsaved { keep, discard }

class _LessonSessionState extends State<LessonSession> {
  late final draft = TextEditingController(text: widget.opening?.text);
  late final picture = PictureDraft(
    sources: [
      if (widget.scenes == SceneMode.off) _drawing,
      ...widget.pictures ?? pictureSources,
    ],
    pasted: pastedPicture,
    held: switch (widget.opening?.picture) {
      null => null,
      final bytes => (bytes: bytes, upload: null, text: ''),
    },
  );

  /// The Library text that goes with the draft.
  late SavedSource? material = widget.opening?.material;
  bool picking = false;

  /// Keeps the answer on this device until it is sent.
  KeptWords? words;

  /// An answer from an earlier visit that was on its way when it ended.
  Words? arriving;

  /// The text that opened the Library, when it was dropped here.
  List<XFile>? dropped;
  late String? thread = widget.threadId;
  late final PictureSource _drawing = (
    label: 'Attach my drawing',
    icon: Icons.draw_outlined,
    take: () async {
      setState(() => drawn = false);
      final page = await board.currentState?.show();
      if (page == null) throw PictureFailure.blank;
      return preparePicture(page);
    },
  );

  /// The learner drew something that they have not shown yet.
  bool drawn = false;
  StreamSubscription<List<Turn>>? feed;
  Future<void>? write;
  Timer? timeout;
  final backoff = Backoff();
  List<Exchange> exchanges = [];
  String? activity;
  LessonPhase phase = LessonPhase.ready;
  String? notice;
  late final AppLifecycleListener lifecycle;
  bool hidden = false;
  bool closing = false;
  bool expired = false;
  bool get active => mounted && !closing;

  /// Exists once the lesson does, and outlives every exchange.
  Exchange? boardTurn;
  final board = GlobalKey<NetworkLessonState>();
  SceneSync? scene;
  bool settling = false;
  Finishing finishing = Finishing.idle;

  /// The server has the lesson as finished.
  bool finished = false;

  /// Telling the server, while that lasts. Leaving waits for it, so Home hears
  /// what really happened.
  Future<void>? finish;
  bool asking = false;

  // Match a new learner row, even when two answers have identical text.
  ({int after, String text, String? picture, SavedSource? material})? pending;
  bool uncertain = false;
  bool retryReply = false;

  /// Another key or connection would solve it.
  bool fixable = false;

  /// The turn whose reply the tutor was told to stop. It takes a moment to
  /// arrive, and asking twice does nothing.
  int? stopping;

  /// What was said for the draft, for the tutor to hear.
  final spoken = SpokenAnswer();

  @override
  void initState() {
    super.initState();
    unawaited(widget.lessons.planVoice(spoken, widget.provider));
    lifecycle = AppLifecycleListener(
      onHide: () => hidden = true,
      onResume: _resume,
    );
    if (thread != null) _watch();
  }

  /// The app can have closed in the middle of an answer.
  Future<void> _keepWords() async {
    words = widget.drafts?.words(thread!, draft);
    final kept = await words?.restore();
    if (kept == null || !active) return;
    if (draft.text.isEmpty) {
      draft.value = TextEditingValue(
        text: kept.text,
        selection: TextSelection.collapsed(offset: kept.text.length),
      );
    }
    if (kept.after != null) arriving = kept;
    _dropArrived();
  }

  /// Takes away an answer from an earlier visit that did arrive.
  void _dropArrived() {
    final sent = arriving;
    if (sent == null) return;
    final text = sent.text.trim();
    if (exchanges.any((e) => e.order > sent.after! && e.request == text)) {
      arriving = null;
      if (draft.text.trim() != text) return;
      draft.clear();
      picture.clear();
      material = null;
    }
  }

  Future<void> _resume() async {
    if (!hidden) return;
    hidden = false;
    scene?.resume();
    await write;
    if (!active ||
        feed == null ||
        phase == LessonPhase.blocked ||
        phase == LessonPhase.connecting) {
      return;
    }
    await _watch();
  }

  @override
  void dispose() {
    lifecycle.dispose();
    timeout?.cancel();
    backoff.cancel();
    feed?.cancel();
    scene?.dispose();
    words?.dispose();
    draft.dispose();
    picture.dispose();
    spoken.dispose();
    super.dispose();
  }

  /// Leaves on the learner's request, after saving the scene or asking.
  Future<void> _askToLeave() async {
    if (!active || settling) return;
    // Leaving would throw away an answer that is still on its way, and hide
    // why it was refused.
    if (write != null) {
      setState(() => settling = true);
      final delivered = await _delivered();
      if (!active) return;
      setState(() => settling = false);
      if (!delivered || uncertain) return;
    }
    if (scene case final open? when open.unsaved) {
      setState(() => settling = true);
      final saved = await open.saveOrPause();
      if (!active) return;
      final leave = saved || await _leaveUnsaved(open);
      if (!active) return;
      setState(() => settling = false);
      if (!leave) {
        setState(() => finishing = Finishing.idle);
        return open.resumeSaving();
      }
    }
    await _leave();
  }

  /// Waits for an answer that is on its way. False when it was not sent and
  /// is back in the answer line, with the reason on screen.
  Future<bool> _delivered() async {
    // Asking again for a reply sends no answer that could be lost.
    final answering = phase == LessonPhase.sending || pending != null;
    await write;
    return !answering ||
        pending != null ||
        (draft.text.trim().isEmpty && !picture.held && material == null);
  }

  /// Asks what to do with work the account does not have. False stays.
  Future<bool> _leaveUnsaved(SceneSync open) async {
    final kept = await open.isKept();
    if (!mounted || closing) return false;
    asking = true;
    final choice = await showDialog<_Unsaved>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Your circuit isn’t saved to your account'),
        content: Text(
          kept
              ? 'Your latest changes are kept on this device. They’ll be back when you open the circuit in this lesson again.'
              : 'Your latest changes will be lost if you leave now.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, _Unsaved.discard),
            child: Text(kept ? 'Discard changes' : 'Leave anyway'),
          ),
          if (kept)
            TextButton(
              onPressed: () => Navigator.pop(context, _Unsaved.keep),
              child: const Text('Leave'),
            ),
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Stay'),
          ),
        ],
      ),
    );
    asking = false;
    if (choice == _Unsaved.discard) open.discard();
    return choice != null;
  }

  void _sceneRefused(Exception reason) =>
      unawaited(_leave(sessionExpired: reason == AuthFailure.expired));

  void _addToDraft(String line) {
    final text = draft.text.trimRight();
    final next = text.isEmpty ? line : '$text\n$line';
    draft.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
  }

  Future<void> _leave({bool sessionExpired = false}) async {
    expired |= sessionExpired;
    if (!active) return;
    // An expired session must not leave a question over the sign-in screen.
    if (asking) Navigator.of(context, rootNavigator: true).pop();
    setState(() => closing = true);
    timeout?.cancel();
    backoff.cancel();
    // A late 401 can clear storage. Retire both JWT users before sign-in.
    await feed?.cancel();
    await scene?.close();
    await write;
    await finish;
    // What was refused goes along to a new lesson instead.
    final rejected = !expired && phase == LessonPhase.blocked;
    await (rejected || finished ? words?.forget() : words?.save());
    if (mounted) {
      final unsent =
          draft.text.trim().isNotEmpty || picture.held || material != null
          ? (text: draft.text, picture: picture.bytes, material: material)
          : null;
      if (thread case final id?) {
        widget.keep?.call(id, rejected || finished ? null : unsent);
      }
      widget.onLeave(
        expired: expired,
        finished: finished,
        rejectedDraft: rejected ? unsent : null,
      );
    }
  }

  /// The learner calls it done.
  Future<void> _finish() async {
    if (!active || thread == null || finishing == Finishing.saving) return;
    setState(() => finishing = Finishing.saving);
    // An answer that arrives after the lesson is finished opens it again.
    final delivered = await _delivered();
    if (!active) return;
    if (!delivered) return setState(() => finishing = Finishing.idle);
    if (!await (board.currentState?.settle() ?? Future.value(true))) {
      if (active) setState(() => finishing = Finishing.idle);
      return;
    }
    if (!active) return;
    // Once the lesson can be read again, a lost answer is known not to be there.
    if (!uncertain || phase == LessonPhase.ready) {
      await (finish = _markFinished());
    }
    if (!active) return;
    if (finished) return _goHome();
    setState(() => finishing = Finishing.failed);
  }

  Future<void> _markFinished() async {
    try {
      await widget.lessons.finish(thread!);
      finished = true;
    } on Exception catch (error) {
      if (error == AuthFailure.expired) {
        // Leaving waits for this, so it cannot be waited for here.
        unawaited(_leave(sessionExpired: true));
      }
    } finally {
      finish = null;
    }
  }

  void _goHome() {
    final canvas = board.currentState;
    canvas == null ? _askToLeave() : canvas.finish();
  }

  void _send() {
    final text = draft.text.trim();
    if (!active ||
        write != null ||
        phase != LessonPhase.ready ||
        picture.reading ||
        (text.isEmpty && !picture.held && material == null)) {
      return;
    }
    // A phone keyboard makes room for the reply.
    if (!hasKeys) FocusScope.of(context).unfocus();
    setState(() {
      notice = null;
      phase = LessonPhase.sending;
    });
    write = _submit(text).whenComplete(() {
      write = null;
      if (active) setState(() {});
    });
  }

  /// A lesson sends every text it has to the tutor on each turn, so the server
  /// takes no more than this.
  static const _mostTexts = 3;

  void _dropped(List<XFile> files) {
    if (widget.library != null && files.length == 1 && isSource(files.single)) {
      _pickMaterial(files);
    } else {
      picture.takeFrom(() => droppedPicture(files));
    }
  }

  void _pickMaterial([List<XFile>? files]) {
    if (exchanges.where((e) => e.material != null).length >= _mostTexts) {
      setState(() => notice = MaterialFailure.lessonFull.message);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      picking = true;
      dropped = files;
    });
  }

  Future<void> _submit(String text) async {
    try {
      final added = material;
      // The server takes one upload once. With another text along it is another
      // message, so it needs an upload of its own.
      final shown = await picture.upload(
        [text, ?added?.id].join('\n'),
        widget.lessons.upload,
      );
      if (!active) return;
      final recordings = await widget.lessons.record(spoken, text);
      if (!active) return;
      thread ??= await widget.lessons.start(widget.provider);
      if (!active) return;
      if (feed == null) {
        await widget.onStarted(thread!);
        if (!active) return;
      }
      uncertain = finished = false;
      pending = (
        after: exchanges.lastOrNull?.order ?? -1,
        text: text,
        picture: shown?.url,
        material: added,
      );
      arriving = null;
      words?.sending(pending!.after);
      await widget.lessons.send(
        thread!,
        text,
        picture: shown?.name,
        material: added?.id,
        recordings: recordings,
      );
      if (!active) return;
      if (feed == null) {
        await _watch();
      } else if (pending != null && phase != LessonPhase.interrupted) {
        _waitForReply();
      }
    } on PictureFailure catch (reason) {
      // Nothing was sent, and the draft is still there to send.
      if (!active) return;
      pending = null;
      if (reason == PictureFailure.gone) picture.forget();
      // Without its updates the lesson must reconnect before it can send.
      if (phase == LessonPhase.interrupted) return;
      setState(() {
        phase = LessonPhase.ready;
        notice = reason.message;
      });
    } on MaterialFailure catch (reason) {
      // Nothing was sent. The words and picture can still go without the text.
      if (!active) return;
      pending = null;
      material = null;
      if (phase == LessonPhase.interrupted) return;
      setState(() {
        phase = LessonPhase.ready;
        notice = reason == MaterialFailure.removed
            ? 'This text was deleted from your Library. Choose another text.'
            : reason.message;
      });
    } on LessonRejection catch (reason) {
      if (!active) return;
      timeout?.cancel();
      pending = null;
      // This write was refused. Retire the feed so later snapshots cannot
      // enable another send on the same connection.
      phase = LessonPhase.blocked;
      notice = reason.message;
      await feed?.cancel();
    } on Exception catch (error) {
      if (error == AuthFailure.expired) {
        unawaited(_leave(sessionExpired: true));
      } else if (error == LessonFailure.inaccessible) {
        unawaited(_leave());
      } else if (active && error == AuthFailure.storage && pending == null) {
        setState(() {
          phase = LessonPhase.ready;
          notice = AuthFailure.storage.message;
        });
      } else if (active && thread == null) {
        setState(() {
          phase = LessonPhase.ready;
          notice =
              'Couldn’t start a lesson. Check your connection and try again.';
        });
      } else if (active && pending != null) {
        // Only a new snapshot can tell us whether this write landed.
        uncertain = true;
        await _watch();
      }
    }
  }

  void _reconnect() {
    if (!active || write != null || phase != LessonPhase.interrupted) return;
    if (!retryReply) {
      unawaited(_watch());
      return;
    }
    write = _retry().whenComplete(() {
      write = null;
      if (active) setState(() {});
    });
  }

  Future<void> _retry() async {
    setState(() {
      phase = LessonPhase.connecting;
      notice = null;
    });
    try {
      await feed?.cancel();
      if (!active) return;
      await widget.lessons.retryReply(thread!, home: false);
      if (active) await _watch();
    } on LessonRejection catch (reason) {
      if (active) {
        setState(() {
          phase = LessonPhase.blocked;
          notice = reason.message;
        });
      }
    } on Exception catch (error) {
      if (error == AuthFailure.expired || error == LessonFailure.inaccessible) {
        unawaited(_leave(sessionExpired: error == AuthFailure.expired));
      } else {
        _failedReply();
      }
    }
  }

  /// [quietly] leaves the screen as it is until there is news.
  Future<void> _watch({bool quietly = false}) async {
    retryReply = false;
    timeout?.cancel();
    backoff.cancel();
    unawaited(widget.lessons.planVoice(spoken, widget.provider));
    if (words == null) unawaited(_keepWords());
    if (widget.scenes != SceneMode.off) {
      scene ??= SceneSync(
        lessons: widget.lessons,
        threadId: thread!,
        readOnly: widget.scenes == SceneMode.readOnly,
        onRefused: _sceneRefused,
        drafts: widget.drafts,
      );
    }
    if (!quietly) {
      setState(() {
        phase = pending == null ? LessonPhase.connecting : LessonPhase.sending;
        notice = null;
      });
    }
    await feed?.cancel();
    if (!active) return;
    timeout = Timer(const Duration(seconds: 20), _interrupt);
    feed = widget.lessons
        .watch(thread!)
        .listen(
          _snapshot,
          onError: (Object error) {
            if (error == AuthFailure.expired) {
              unawaited(_leave(sessionExpired: true));
            } else if (error == LessonFailure.inaccessible) {
              unawaited(_leave());
            } else if (error == ReplyFailure.stopped) {
              _stopped();
            } else if (error is ReplyFailure) {
              _failedReply(error);
            } else {
              _interrupt();
            }
          },
          onDone: _interrupt,
        );
  }

  void _interrupt() {
    if (!active) return;
    timeout?.cancel();
    setState(() {
      phase = LessonPhase.interrupted;
      stopping = null;
      notice = 'Reconnecting… You can keep writing.';
    });
    backoff.plan(_tryAgain);
  }

  void _tryAgain() {
    if (!active || phase != LessonPhase.interrupted || retryReply) return;
    // Coming back to the app reconnects at once.
    if (hidden) return;
    if (write != null) return backoff.plan(_tryAgain);
    unawaited(_watch(quietly: true));
  }

  void _failedReply([ReplyFailure reason = ReplyFailure.refused]) {
    if (!active) return;
    timeout?.cancel();
    setState(() {
      phase = LessonPhase.interrupted;
      retryReply = true;
      fixable = reason.fixable;
      notice = reason.notice(widget.provider);
    });
  }

  Future<void> _stop() async {
    if (!active ||
        stopping == exchanges.last.order ||
        phase != LessonPhase.writing) {
      return;
    }
    final order = exchanges.last.order;
    setState(() => stopping = order);
    try {
      await widget.lessons.stopReply(thread!, home: false, order: order);
    } on Exception catch (error) {
      if (error == AuthFailure.expired) {
        unawaited(_leave(sessionExpired: true));
      }
      if (active && stopping == order) {
        setState(() {
          stopping = null;
          if (phase == LessonPhase.writing) notice = stillWriting;
        });
      }
    }
  }

  /// There are no words to show, so say why the page stays empty.
  void _stopped() {
    // An answer that may still arrive follows the stopped reply, so the
    // lesson goes on from here, with its own warning on screen.
    if (!active || pending != null && !uncertain) return;
    timeout?.cancel();
    setState(() {
      phase = LessonPhase.ready;
      stopping = null;
      if (pending == null) {
        notice = ReplyFailure.stopped.notice(widget.provider);
      }
    });
  }

  void _waitForReply() {
    timeout?.cancel();
    setState(
      () => phase = pending == null ? LessonPhase.writing : LessonPhase.sending,
    );
    timeout = Timer(const Duration(seconds: 60), () {
      if (pending == null) {
        _failedReply();
      } else {
        _interrupt();
      }
    });
  }

  void _snapshot(List<Turn> turns) {
    if (!active) return;
    timeout?.cancel();
    backoff.done();
    final rows = <Exchange>[];
    for (final turn in turns) {
      if (turn.speaker == Speaker.learner) {
        rows.add((
          order: turn.order,
          request: turn.text,
          picture: turn.picture,
          material: turn.material,
          reply: '',
          question: null,
        ));
      } else if (rows.isEmpty) {
        rows.add((
          order: turn.order,
          request: '',
          picture: null,
          material: null,
          reply: turn.text,
          question: turn.question,
        ));
      } else {
        final last = rows.removeLast();
        rows.add((
          order: last.order,
          request: last.request,
          picture: last.picture,
          material: last.material,
          question: turn.question ?? last.question,
          reply: [
            if (last.reply.isNotEmpty) last.reply,
            if (turn.text.isNotEmpty) turn.text,
          ].join('\n\n'),
        ));
      }
    }
    retryReply = false;
    exchanges = rows;
    final illustration = rows
        .where((row) => row.question?.diagram != null)
        .lastOrNull;
    if (illustration != null && illustration.order > (boardTurn?.order ?? -1)) {
      boardTurn = illustration;
    }
    activity = turns.lastOrNull?.activity;
    notice = null;
    _dropArrived();
    if (pending case final sent?) {
      if (rows.any(
        (e) =>
            e.order > sent.after &&
            e.request == sent.text &&
            e.picture == sent.picture &&
            e.material == sent.material?.title,
      )) {
        // A delayed write can arrive after the draft became editable again.
        if (draft.text.trim() == sent.text) draft.clear();
        picture.settle([sent.picture]);
        if (material?.id == sent.material?.id) material = null;
        pending = null;
        uncertain = false;
      } else if (uncertain) {
        notice =
            'Your message may still arrive. Check for it before sending again.';
      }
    }
    if ((widget.tutorFirst && rows.isEmpty) ||
        (pending != null && !uncertain) ||
        (rows.lastOrNull?.reply == '' && rows.lastOrNull?.question == null) ||
        turns.any((t) => t.streaming)) {
      _waitForReply();
    } else {
      setState(() => phase = LessonPhase.ready);
    }
  }

  @override
  Widget build(BuildContext context) => AbsorbPointer(
    absorbing: closing,
    child: Covered(
      over: picking
          ? widget.library!(
              add: (source) => setState(() {
                material = source;
                picking = false;
              }),
              back: () => setState(() => picking = false),
              onExpired: () => _leave(sessionExpired: true),
              dropped: dropped,
              showPage: (page) {
                setState(() => picking = false);
                picture.put(page);
              },
            )
          : null,
      under: FileDrop(
        study: const Study.board(),
        // The same moments in which the answer itself can be changed.
        onDrop:
            !active ||
                settling ||
                write != null ||
                finishing == Finishing.saving ||
                phase == LessonPhase.sending ||
                phase == LessonPhase.blocked
            ? null
            : _dropped,
        child: LessonStage(
          openNetwork: (turn) => setState(() => boardTurn = turn),
          networkTurn: boardTurn?.order,
          canvas: widget.scenes != SceneMode.off && boardTurn == null
              ? null
              : (focusReply) => NetworkLesson(
                  key: board,
                  store: thread == null
                      ? null
                      : widget.drafts?.network(thread!),
                  inLesson: true,
                  turn: boardTurn?.order,
                  diagram: boardTurn?.question?.diagram,
                  setup: boardTurn?.question?.setup ?? NetworkSetup.explore,
                  leave: _askToLeave,
                  onDrawn: () => setState(() => drawn = true),
                  useResult: phase == LessonPhase.ready && write == null
                      ? (result) {
                          _addToDraft(result);
                          focusReply();
                        }
                      : null,
                ),
          title: widget.title,
          payment: paymentLabel(widget.provider),
          tutorFirst: widget.tutorFirst,
          exchanges: exchanges,
          activity: activity,
          phase: write != null ? LessonPhase.sending : phase,
          retryReply: retryReply,
          manage: retryReply && fixable ? widget.manage : null,
          draft: draft,
          spoken: spoken,
          picture: picture,
          material: material?.title,
          addMaterial: widget.library == null ? null : _pickMaterial,
          dropMaterial: () => setState(() => material = null),
          drawing: drawn && board.currentState?.blank == false
              ? _drawing
              : null,
          send: _send,
          // The first words of the tutor are what the rest answers to.
          stop:
              exchanges.every((e) => !e.answered && e.reply.isEmpty) ||
                  exchanges.last.order == stopping
              ? null
              : _stop,
          stopping: exchanges.lastOrNull?.order == stopping && stopping != null,
          reconnect: _reconnect,
          leave: _goHome,
          finish: thread == null ? null : _finish,
          finishing: finishing,
          notice: settling && write == null
              ? 'Saving your circuit before you leave…'
              : notice,
          bench: switch (scene) {
            null => null,
            final open => SceneBench(
              sync: open,
              // A write in progress still has to recognize its own text.
              addToDraft: phase == LessonPhase.ready && write == null
                  ? _addToDraft
                  : null,
            ),
          },
        ),
      ),
    ),
  );
}
