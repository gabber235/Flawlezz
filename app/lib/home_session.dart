import 'dart:async';

import 'package:file_selector/file_selector.dart' show XFile;
import 'package:learner_ui/connection.dart';
import 'package:learner_ui/covered.dart';
import 'package:learner_ui/home.dart';
import 'package:learner_ui/history.dart';
import 'package:learner_ui/keys.dart';
import 'package:learner_ui/picture.dart';
import 'package:learner_ui/source.dart';
import 'package:learner_ui/update_note.dart';
import 'package:learner_ui/voice.dart';
import 'package:material_ui/material_ui.dart';

import 'auth.dart';
import 'backoff.dart';
import 'connections.dart';
import 'documents.dart';
import 'file_drop.dart';
import 'lessons.dart';
import 'kept_words.dart';
import 'library.dart';
import 'memory.dart';
import 'picture.dart';
import 'scene_draft.dart';
import 'visit.dart';

/// What was said in a visit, and what the learner had ready but not sent.
typedef HomeChat = ({
  List<Turn> turns,
  String draft,
  List<Attachment> attached,
  Outgoing? late,
});
const HomeChat nothingSaid = (turns: [], draft: '', attached: [], late: null);

/// A message as it was sent, and the last turn before it. [added] is null until
/// everything that goes along has been handed over.
typedef Outgoing = ({int after, String text, Added? added});

class HomeSession extends StatefulWidget {
  const HomeSession({
    super.key,
    required this.lessons,
    required this.auth,
    required this.visit,
    required this.save,
    required this.now,
    required this.onLesson,
    required this.onExpired,
    this.connectionError,
    required this.manage,
    required this.switchTo,
    required this.connections,
    required this.onStarted,
    this.remembered = nothingSaid,
    this.remember,
    this.pictures,
    this.updates,
    this.drafts,
  });

  /// What this visit held when it was last on screen.
  final HomeChat remembered;

  /// Keeps the conversation of the visit with this key, which can be a newer
  /// one than Home was opened with.
  final void Function(String visit, HomeChat said)? remember;

  /// Where a picture can come from, on this device unless a test says so.
  final List<AttachmentSource>? pictures;

  /// Null for an app that does not update itself.
  final Updates? updates;

  /// What this device keeps of lessons and of the unsent message.
  final SceneDrafts? drafts;

  final Lessons lessons;
  final Auth auth;
  final HomeVisit visit;
  final DateTime Function() now;
  final Future<void> Function(HomeVisit visit) save;
  final Future<void> Function(ActiveLesson lesson) onStarted;
  final ValueChanged<ActiveLesson?> onLesson;
  final VoidCallback onExpired;
  final String? connectionError;
  final VoidCallback manage;
  final ValueChanged<String> switchTo;
  final Connections? connections;

  @override
  State<HomeSession> createState() => _HomeSessionState();
}

class _HomeSessionState extends State<HomeSession> {
  late HomeVisit visit = widget.visit;
  late final AppLifecycleListener lifecycle;
  late final draft = TextEditingController(text: widget.remembered.draft);
  late final attached = Attachments(
    sources: [...widget.pictures ?? pictureSources, documentSource],
    pasted: pastedPicture,
    held: widget.remembered.attached,
  );

  /// Keeps the message on this device until it is sent.
  late final KeptWords? words = widget.drafts?.homeWords(
    draft,
    () => visit.key,
    onKept: _atWork,
  );

  /// A message that was on its way when the app closed.
  Words? arriving;
  StreamSubscription<List<Turn>>? feed;
  Timer? timeout;
  final backoff = Backoff();
  late List<Turn> turns = widget.remembered.turns;
  Proposal? proposal;
  String? thread, notice;

  bool busy = false, closing = false, interrupted = false, received = false;
  bool hidden = false;
  bool _covered = false, _deferredResume = false;

  /// Since when another window has the focus. A computer that sleeps, or an
  /// app left open behind others, never hides this one.
  DateTime? _unfocused;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _covered = !TickerMode.valuesOf(context).enabled;
    if (!_covered && _deferredResume) _resume();
  }

  Future<Trial?> _balance() async {
    try {
      return await ModelConnections(widget.auth).balance();
    } on AuthFailure catch (failure) {
      if (failure == AuthFailure.expired) _run(() => _exit(widget.onExpired));
      rethrow;
    }
  }

  _History? history;

  /// The newest lesson, offered above the composer.
  RecentLesson? last;
  int _search = 0;
  bool memory = false, library = false, attaching = false;
  bool savingLesson = false;
  bool retryReply = false;

  /// Nobody can pay for the next reply until the learner changes something.
  bool refused = false;

  /// The turn whose reply the tutor was told to stop. It takes a moment to
  /// arrive, and asking twice does nothing.
  int? stopping;

  /// The last message stays without a reply, as the learner chose.
  bool stopped = false;
  Future<void> queue = Future.value();
  Outgoing? sent;

  /// A message that may still arrive after the draft became editable again.
  late Outgoing? late = widget.remembered.late;

  /// Lessons asked for in the Library. The same request keeps its key while
  /// Home is open, so trying again never starts a second lesson.
  final launchKeys = <(String source, String ask), String>{};

  /// A picture or recording is on its way, which has a time limit of its own.
  bool uploading = false;

  /// What was said for the draft, for the tutor to hear.
  final spoken = SpokenAnswer();
  bool get active => mounted && !closing;
  bool get waiting =>
      !received ||
      turns.isEmpty ||
      turns.last.speaker == Speaker.learner && !stopped ||
      turns.any((t) => t.streaming) ||
      sent != null;

  @override
  void initState() {
    super.initState();
    lifecycle = AppLifecycleListener(
      onInactive: () => _unfocused ??= widget.now(),
      onHide: _hide,
      onResume: _resume,
    );
    _restoreWords();
    if (visit.pending != null) {
      interrupted = true;
      notice = 'Check whether your lesson started.';
    } else {
      _run(_open);
      _findLast();
    }
  }

  /// The app can have closed in the middle of a message.
  Future<void> _restoreWords() async {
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

  /// Takes away a message that did arrive after the app closed.
  void _dropArrived() {
    final sent = arriving;
    if (sent == null) return;
    final text = sent.text.trim();
    if (turns.any(
      (t) =>
          t.speaker == Speaker.learner &&
          t.order > sent.after! &&
          t.text == text,
    )) {
      arriving = null;
      if (draft.text.trim() == text) draft.clear();
    }
  }

  /// Someone who is writing is not away. Without this the visit would count
  /// from when it was opened, and a crash would take the words along.
  void _atWork() {
    final at = widget.now();
    if (hidden ||
        !active ||
        at.difference(visit.awaySince) < const Duration(minutes: 1)) {
      return;
    }
    _run(quietly: true, () async {
      visit.awaySince = at;
      try {
        await widget.save(visit);
      } on AuthFailure {
        // The words are kept, and the next ones try again.
      }
    });
  }

  /// Home works without this, so a failure only leaves the offer out.
  Future<void> _findLast() async {
    final search = ++_search;
    try {
      final newest = await widget.lessons.newest();
      if (active && search == _search) setState(() => last = newest);
    } on Exception {
      return;
    }
  }

  @override
  void dispose() {
    closing = true;
    lifecycle.dispose();
    timeout?.cancel();
    backoff.cancel();
    feed?.cancel();
    words?.dispose();
    draft.dispose();
    attached.dispose();
    spoken.dispose();
    super.dispose();
  }

  // Keep lifecycle writes in order with the visit key and pending Start.
  void _run(Future<void> Function() action, {bool quietly = false}) {
    if (!active) return;
    if (!quietly) setState(() => busy = true);
    late final Future<void> task;
    task = queue.then((_) async {
      if (!active) return;
      try {
        await action();
      } on Exception catch (error) {
        if (!active) return;
        if (error == AuthFailure.expired) {
          await _exit(widget.onExpired);
        } else if (error case final LessonRejection reason
            when turns.isNotEmpty) {
          // The chat stays, and so does the message, to send it once this
          // is solved.
          timeout?.cancel();
          setState(() {
            refused = true;
            notice = reason.message;
          });
        } else {
          refused = error is LessonRejection;
          _interrupt(switch (error) {
            LessonRejection reason => reason.message,
            AuthFailure.storage => AuthFailure.storage.message,
            _ when visit.pending != null =>
              'We couldn’t tell if your lesson started. Try again to open the same lesson.',
            _ => null,
          });
        }
      } finally {
        if (active && task == queue) setState(() => busy = false);
      }
    });
    queue = task;
  }

  void _hide() {
    _deferredResume = false;
    if (hidden || !active) return;
    hidden = true;
    final at = widget.now();
    _run(() async {
      visit.awaySince = at;
      await widget.save(visit);
    });
  }

  void _resume() {
    if (!active) return;
    final at = widget.now();
    if (!hidden) {
      final since = _unfocused;
      if (since == null || at.difference(since) < HomeVisit.lasts) {
        _unfocused = null;
        return;
      }
      visit.awaySince = since;
    }
    // Connection settings can outlive a visit. Only reopen when the chat
    // becomes visible again, after any change of payer has taken effect.
    _deferredResume = _covered;
    if (_covered) return;
    hidden = false;
    _unfocused = null;
    _run(() async {
      if (visit.pending != null) return;
      if (visit.expired(at)) {
        await _stop();
        if (!active) return;
        // Show the new visit before requesting its greeting.
        setState(() {
          history = null;
          visit = HomeVisit.fresh(visit.provider, at);
        });
        draft.clear();
        attached.clear();
        turns = [];
        sent = late = arriving = null;
        stopping = null;
        thread = null;
      }
      // Another device may have finished it or started a newer one.
      unawaited(_findLast());
      await _open();
    });
  }

  Future<void> _stop() async {
    timeout?.cancel();
    backoff.cancel();
    await feed?.cancel();
    feed = null;
  }

  Future<void> _exit(VoidCallback done) async {
    closing = true;
    widget.remember?.call(visit.key, (
      turns: turns,
      draft: draft.text,
      attached: attached.items,
      late: sent ?? late,
    ));
    await _stop();
    await words?.save();
    if (mounted) done();
  }

  /// [quietly] leaves the screen as it is until there is news.
  Future<void> _open({String? message, bool quietly = false}) async {
    await _stop();
    if (!active) return;
    setState(() {
      retryReply = received = false;
      if (quietly) return;
      interrupted = refused = false;
      proposal = null;
      notice = message;
    });
    unawaited(widget.lessons.planVoice(spoken, visit.provider));
    if (!hidden) visit.awaySince = widget.now();
    await widget.save(visit);
    if (!active) return;
    thread ??= await widget.lessons.openHome(visit.provider, visit.key);
    if (!active) return;
    _arm();
    feed = widget.lessons
        .watchHome(thread!, (next) {
          if (!active) return;
          setState(
            () => proposal =
                visit.usedProposal != null && next?.id == visit.usedProposal
                ? null
                : next,
          );
        })
        .listen(
          _snapshot,
          onError: (Object error) {
            if (error == AuthFailure.expired) {
              _run(() => _exit(widget.onExpired));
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

  Future<void> _stopReply() async {
    if (!active || stopping == turns.last.order) return;
    final order = turns.last.order;
    setState(() => stopping = order);
    try {
      await widget.lessons.stopReply(thread!, home: true, order: order);
    } on Exception catch (error) {
      if (error == AuthFailure.expired) _run(() => _exit(widget.onExpired));
      if (active && stopping == order) {
        setState(() {
          stopping = null;
          if (waiting && !interrupted) notice = stillWriting;
        });
      }
    }
  }

  void _stopped() {
    if (!active || sent != null) return;
    timeout?.cancel();
    setState(() {
      stopped = true;
      stopping = null;
      if (late == null) notice = ReplyFailure.stopped.notice(visit.provider);
    });
  }

  void _arm() {
    timeout?.cancel();
    timeout = Timer(const Duration(seconds: 60), () {
      if (uploading) return _arm();
      if (received && sent == null && waiting) {
        _failedReply();
      } else {
        _interrupt();
      }
    });
  }

  void _failedReply([ReplyFailure reason = ReplyFailure.refused]) {
    retryReply = true;
    refused = reason.fixable;
    _interrupt(reason.notice(visit.provider));
  }

  Future<void> _reconnect() async {
    if (retryReply && thread != null) {
      await _stop();
      if (!active) return;
      try {
        await widget.lessons.retryReply(thread!, home: true);
      } on Exception catch (error) {
        if (error == AuthFailure.expired || error is LessonRejection) rethrow;
        // It may have arrived. Watching again tells, also once the connection
        // is back, and offers to try again if the reply is still missing.
      }
      if (!active) return;
    }
    await _open();
  }

  void _interrupt([String? message]) {
    if (!active) return;
    timeout?.cancel();
    setState(() {
      interrupted = true;
      stopping = null;
      notice =
          message ??
          (turns.isEmpty
              ? 'Your tutor can’t be reached. Trying again…'
              : 'Reconnecting… You can keep writing.');
    });
    // A refusal, or a tutor that stays silent, is for the learner to retry.
    if (message == null) backoff.plan(_tryAgain);
  }

  void _tryAgain() {
    if (!active || !interrupted || retryReply || visit.pending != null) return;
    // Coming back to the app reconnects at once.
    if (hidden) return;
    if (busy) return backoff.plan(_tryAgain);
    _run(() => _open(quietly: true), quietly: true);
  }

  void _snapshot(List<Turn> rows) {
    if (!active) return;
    backoff.done();
    setState(() {
      // Updates that come late, after this gave up on them, are as good as
      // those of a new connection. A refusal is for the learner to solve.
      if (interrupted &&
          !retryReply &&
          (!received || !refused && visit.pending == null)) {
        interrupted = false;
        notice = null;
      }
      if (stopped) {
        stopped = false;
        notice = null;
      }
      turns = rows;
      _dropArrived();
      // Also when it was sent before this screen was last left.
      if (attached.settle(rows.map((t) => t.added)) case final words?) {
        if (draft.text.trim() == words) draft.clear();
      }
      if (sent ?? late case final pending?) {
        if (rows.any(
          (t) =>
              t.speaker == Speaker.learner &&
              t.order > pending.after &&
              t.text == pending.text &&
              t.added == pending.added,
        )) {
          if (draft.text.trim() == pending.text) draft.clear();
          attached.delivered();
          sent = late = null;
          notice = null;
        } else if (!received) {
          notice =
              'Your message may still arrive. Check for it before sending again.';
          late = pending;
          sent = null;
        }
      }
      received = true;
      timeout?.cancel();
      if (!waiting && notice == stillWriting) notice = null;
      if (waiting) {
        _arm();
      } else if (retryReply) {
        retryReply = interrupted = refused = false;
        notice = null;
      }
    });
  }

  void _send(String value) {
    final text = value.trim();
    if (busy ||
        waiting ||
        interrupted ||
        attached.reading ||
        (text.isEmpty && !attached.held)) {
      return;
    }
    if (!hasKeys) FocusScope.of(context).unfocus();
    draft.text = text;
    final after = turns.last.order;
    // Until it is handed over, no message can be taken for this one.
    sent = (
      after: after,
      text: text,
      added: attached.held ? null : const Added(),
    );
    late = arriving = null;
    words?.sending(after);
    notice = null;
    refused = false;
    _arm();
    _run(() async {
      try {
        uploading = true;
        final List<String> recordings;
        final Handover along;
        try {
          recordings = await widget.lessons.record(spoken, text);
          along = await attached.upload(
            text,
            picture: widget.lessons.upload,
            document: widget.lessons.keep,
          );
        } finally {
          uploading = false;
        }
        if (!active) return;
        sent = (after: after, text: text, added: along.added);
        _arm();
        await widget.lessons.sendHome(
          thread!,
          text,
          pictures: along.pictures,
          materials: along.materials,
          recordings: recordings,
        );
      } on PictureFailure catch (reason) {
        // Nothing was sent, and the draft is still there to send.
        if (!active) return;
        timeout?.cancel();
        if (reason == PictureFailure.gone) attached.forgetPictures();
        setState(() {
          sent = null;
          if (!interrupted) notice = reason.message;
        });
      } on LibraryFailure catch (reason) {
        // Nothing was sent, and the draft is still there to send.
        if (!active) return;
        timeout?.cancel();
        setState(() {
          sent = null;
          if (!interrupted) notice = reason.message;
        });
      } on MaterialFailure catch (reason) {
        // Nothing was sent. The rest can go without what the Library had.
        if (!active) return;
        timeout?.cancel();
        attached.forgetTexts();
        setState(() {
          sent = null;
          if (!interrupted) {
            notice = reason == MaterialFailure.removed
                ? 'A file is no longer in your Library and was removed from your message. Check your message and send it again.'
                : reason.message;
          }
        });
      } on LessonRejection {
        sent = null;
        rethrow;
      } on Exception catch (error) {
        if (error == AuthFailure.expired) rethrow;
        if (active && sent != null) await _open();
      }
    });
  }

  Future<void> _start() async {
    final pair = visit.pending!;
    final title = proposal?.id == pair.proposalId ? proposal!.pick.title : null;
    await _stop();
    if (!active) return;
    await widget.save(visit);
    if (!active) return;
    final String id;
    try {
      id = await widget.lessons.startLesson(pair.threadId, pair.proposalId);
    } on HomeFailure {
      visit.pending = null;
      await _open(message: 'The plan changed. Review it before starting.');
      return;
    } on LessonRejection catch (reason) {
      visit.pending = null;
      await widget.save(visit);
      await _open(message: reason.message);
      if (active) setState(() => refused = true);
      return;
    }
    await _enter((
      threadId: id,
      provider: visit.provider,
      tutorFirst: true,
      title: title,
    ));
  }

  Future<void> _enter(ActiveLesson lesson) async {
    await widget.onStarted(lesson);
    if (mounted) await _exit(() => widget.onLesson(lesson));
  }

  void _loadHistory(_History current) {
    if (busy) return;
    history = current;
    current.error = null;
    _run(() async {
      final count = current.rows.length;
      try {
        // The server paginates before filtering threads without activity.
        do {
          final page = await widget.lessons.list(current.cursor);
          if (!active || history != current) return;
          if (page.next != null && !current.cursors.add(page.next!)) {
            throw AuthFailure.unavailable;
          }
          for (final lesson in page.lessons) {
            current.rows.putIfAbsent(lesson.threadId, () => lesson);
          }
          current.cursor = page.next;
        } while (current.rows.length == count && current.cursor != null);
      } on Exception catch (error) {
        if (error == AuthFailure.expired) rethrow;
        current.error = 'Recent lessons are unavailable.';
      }
    });
  }

  Future<bool?> _deleteLesson(RecentLesson row) async {
    // Clears this device also when Home is gone by the time it is deleted.
    final forget = widget.drafts?.forget;
    try {
      await widget.lessons.remove(row.threadId);
    } on Exception catch (error) {
      if (error != AuthFailure.expired) return false;
      _run(() => _exit(widget.onExpired));
      return null;
    }
    await forget?.call(row.threadId);
    if (!active) return true;
    final current = history;
    setState(() {
      current?.rows.remove(row.threadId);
      if (last?.threadId == row.threadId) last = null;
    });
    unawaited(_findLast());
    if (current != null && current.rows.isEmpty && current.cursor != null) {
      _loadHistory(current);
    }
    return true;
  }

  Future<bool?> _renameLesson(RecentLesson row, String name) async {
    try {
      await widget.lessons.rename(row.threadId, name);
    } on Exception catch (error) {
      if (error != AuthFailure.expired) return false;
      _run(() => _exit(widget.onExpired));
      return null;
    }
    if (!active) return true;
    RecentLesson named(RecentLesson lesson) => (
      threadId: lesson.threadId,
      provider: lesson.provider,
      lastActivityAt: lesson.lastActivityAt,
      preview: name,
      finished: lesson.finished,
    );
    setState(() {
      if (history?.rows[row.threadId] case final shown?) {
        history!.rows[row.threadId] = named(shown);
      }
      if (last case final latest? when latest.threadId == row.threadId) {
        last = named(latest);
      }
    });
    // An earlier look for the last lesson may still bring its old name.
    unawaited(_findLast());
    return true;
  }

  Future<List<RecentLesson>?> _searchLessons(String words) async {
    try {
      return await widget.lessons.search(words);
    } on Exception catch (error) {
      if (error == AuthFailure.expired) {
        _run(() => _exit(widget.onExpired));
      }
      return null;
    }
  }

  void _continueLesson(RecentLesson row) {
    if (busy) return;
    savingLesson = true;
    _run(() async {
      try {
        // Even a lesson still waiting for its opening reply can be listed.
        await _enter((
          threadId: row.threadId,
          provider: row.provider,
          tutorFirst: true,
          title: row.preview,
        ));
      } on AuthFailure catch (failure) {
        if (failure != AuthFailure.storage) rethrow;
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(failure.message)));
        }
      } finally {
        savingLesson = false;
      }
    });
  }

  @override
  Widget build(BuildContext context) => Covered(
    under: FileDrop(
      onDrop: busy || sent != null || visit.pending != null ? null : _dropped,
      child: ListenableBuilder(
        listenable: attached,
        // Unsent words are kept on this device. Files are not.
        builder: (context, stage) => UpdateNote(
          updates: widget.updates,
          free: !busy && sent == null && !attached.held && !attached.reading,
          child: stage!,
        ),
        child: _conversation(),
      ),
    ),
    over: _section(),
  );

  void _dropped(List<XFile> files) => attached.readAll(readDropped(files));

  Widget? _section() {
    if (library || attaching) {
      void close() => setState(() => attaching = library = false);
      return LibraryScreen(
        auth: widget.auth,
        launchKeys: launchKeys,
        provider: visit.provider,
        enter: attaching ? null : _enter,
        add: attaching
            ? (sources) {
                close();
                sources.forEach(attached.add);
              }
            : null,
        back: close,
        onExpired: () => _run(() => _exit(widget.onExpired)),
      );
    }
    if (memory) {
      return MemoryScreen(
        auth: widget.auth,
        now: widget.now,
        back: () => setState(() => memory = false),
        review: (request) {
          final written = draft.text.trimRight();
          final next = written.isEmpty ? request : '$written\n$request';
          draft.value = TextEditingValue(
            text: next,
            selection: TextSelection.collapsed(offset: next.length),
          );
          setState(() => memory = false);
        },
        onExpired: () => _run(() => _exit(widget.onExpired)),
      );
    }
    if (history case final current?) {
      return LessonHistory(
        lessons: current.rows.values.toList(),
        back: savingLesson ? null : () => setState(() => history = null),
        resume: busy ? null : _continueLesson,
        delete: _deleteLesson,
        rename: _renameLesson,
        search: _searchLessons,
        loading: busy,
        error: current.error,
        more: !busy && (current.cursor != null || current.error != null)
            ? () => _loadHistory(current)
            : null,
      );
    }
    return null;
  }

  Widget _conversation() {
    final pending = visit.pending != null;
    final shown = proposal?.id;
    final manualOnly = proposal != null && shown == null;
    final ready = !busy && !waiting && !interrupted && !pending;
    return HomeStage(
      payment: visit.provider == 'trial'
          ? widget.connections?.trial?.label ?? paymentLabel(visit.provider)
          : paymentLabel(visit.provider),
      balance: visit.provider == 'trial' ? _balance : null,
      options: {
        for (final name in widget.connections?.providers ?? const <String>[])
          if (name != visit.provider)
            name: name == 'trial'
                ? widget.connections!.trial!.label
                : paymentLabel(name),
      },
      switchTo: busy || pending || waiting && !interrupted
          ? null
          : widget.switchTo,
      attach: busy || pending
          ? null
          : () {
              FocusScope.of(context).unfocus();
              setState(() => attaching = true);
            },
      turns: turns,
      draft: draft,
      spoken: spoken,
      attached: attached,
      proposal: !pending || (busy && shown == visit.pending!.proposalId)
          ? proposal
          : null,
      starting: pending && busy,
      resume: switch (last) {
        RecentLesson(preview: final title?) && final lesson
            when !pending && title.trim().isNotEmpty =>
          (
            title: title.trim(),
            open: busy ? null : () => _continueLesson(lesson),
            opening: savingLesson,
          ),
        _ => null,
      },
      send: ready ? _send : null,
      sending: sent != null,
      stop:
          busy ||
              interrupted ||
              !received ||
              sent != null ||
              // The first words of the tutor are what the rest answers to.
              turns.every((t) => t.text.isEmpty && t.added.isEmpty) ||
              turns.last.order == stopping ||
              !waiting
          ? null
          : _stopReply,
      stopping:
          sent == null &&
          waiting &&
          !interrupted &&
          stopping != null &&
          turns.last.order == stopping,
      start: ready && shown != null
          ? () {
              if (busy || proposal?.id != shown || waiting || interrupted) {
                return;
              }
              FocusScope.of(context).unfocus();
              visit.pending = (threadId: thread!, proposalId: shown);
              _run(_start);
            }
          : null,
      writing:
          waiting &&
          !pending &&
          !interrupted &&
          notice == null &&
          widget.connectionError == null &&
          turns.lastOrNull?.streaming != true,
      notice: busy && pending && shown == null
          ? 'Opening your lesson…'
          : notice ??
                widget.connectionError ??
                (turns.lastOrNull?.streaming == true
                    ? turns.last.activity
                    : null),
      retryStart: pending && (!busy || shown == null),
      retryReply: retryReply,
      retry: !busy && interrupted
          ? () => _run(pending ? _start : _reconnect)
          : null,
      choose: refused && !busy ? widget.manage : null,
      manual: !busy && (interrupted && !refused || manualOnly) && !pending
          ? () => _run(() => _exit(() => widget.onLesson(null)))
          : null,
      library: busy || pending
          ? null
          : () {
              FocusScope.of(context).unfocus();
              setState(() => library = true);
            },
      memory: busy || pending
          ? null
          : () {
              FocusScope.of(context).unfocus();
              setState(() => memory = true);
            },
      history: busy || pending
          ? null
          : () {
              FocusScope.of(context).unfocus();
              _loadHistory(_History());
            },
      connections: busy ? null : widget.manage,
    );
  }
}

class _History {
  final rows = <String, RecentLesson>{};
  final cursors = <String>{};
  String? cursor, error;
}
