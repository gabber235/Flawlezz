import 'dart:async';

import 'package:learner_ui/connection.dart';
import 'package:learner_ui/home.dart';
import 'package:learner_ui/history.dart';
import 'package:material_ui/material_ui.dart';

import 'auth.dart';
import 'lessons.dart';
import 'library.dart';
import 'memory.dart';
import 'visit.dart';

class HomeSession extends StatefulWidget {
  const HomeSession({
    super.key,
    required this.lessons,
    required this.auth,
    required this.visit,
    required this.save,
    required this.now,
    required this.onLesson,
    required this.leave,
    required this.onStarted,
  });

  final Lessons lessons;
  final Auth auth;
  final HomeVisit visit;
  final DateTime Function() now;
  final Future<void> Function(HomeVisit visit) save;
  final Future<void> Function(ActiveLesson lesson) onStarted;
  final ValueChanged<ActiveLesson?> onLesson;
  final ValueChanged<bool> leave;

  @override
  State<HomeSession> createState() => _HomeSessionState();
}

class _HomeSessionState extends State<HomeSession> {
  late HomeVisit visit = widget.visit;
  late final AppLifecycleListener lifecycle;
  final draft = TextEditingController();
  StreamSubscription<List<Turn>>? feed;
  Timer? timeout;
  List<Turn> turns = [];
  Proposal? proposal;
  String? thread, notice;
  bool busy = false, closing = false, interrupted = false, received = false;
  bool hidden = false;
  _History? history;
  bool memory = false, library = false;
  bool savingLesson = false;
  bool retryReply = false;
  Future<void> queue = Future.value();
  ({int after, String text})? sent;
  bool get active => mounted && !closing;
  bool get waiting =>
      !received ||
      turns.isEmpty ||
      turns.last.speaker == Speaker.learner ||
      turns.any((t) => t.streaming) ||
      sent != null;

  @override
  void initState() {
    super.initState();
    lifecycle = AppLifecycleListener(onHide: _hide, onResume: _resume);
    if (visit.pending != null) {
      interrupted = true;
      notice = 'Check whether your lesson started.';
    } else {
      _run(_open);
    }
  }

  @override
  void dispose() {
    closing = true;
    lifecycle.dispose();
    timeout?.cancel();
    feed?.cancel();
    draft.dispose();
    super.dispose();
  }

  // Keep lifecycle writes in order with the visit key and pending Start.
  void _run(Future<void> Function() action) {
    if (!active) return;
    setState(() => busy = true);
    late final Future<void> task;
    task = queue.then((_) async {
      if (!active) return;
      try {
        await action();
      } on Exception catch (error) {
        if (!active) return;
        if (error == AuthFailure.expired) {
          await _exit(() => widget.leave(true));
        } else {
          _interrupt(switch (error) {
            LessonRejection reason => reason.message,
            AuthFailure.storage => AuthFailure.storage.message,
            _ when visit.pending != null =>
              'Couldn’t confirm Start. Retry to check the same lesson.',
            _ => 'Home is unavailable. Reconnect or enter a lesson directly.',
          });
        }
      } finally {
        if (active && task == queue) setState(() => busy = false);
      }
    });
    queue = task;
  }

  void _hide() {
    if (hidden || !active) return;
    hidden = true;
    final at = widget.now();
    _run(() async {
      visit.awaySince = at;
      await widget.save(visit);
    });
  }

  void _resume() {
    if (!hidden || !active) return;
    hidden = false;
    final at = widget.now();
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
        turns = [];
        sent = null;
        thread = null;
      }
      await _open();
    });
  }

  Future<void> _stop() async {
    timeout?.cancel();
    await feed?.cancel();
    feed = null;
  }

  Future<void> _exit(VoidCallback done) async {
    closing = true;
    await _stop();
    if (mounted) done();
  }

  Future<void> _open({String? message}) async {
    await _stop();
    if (!active) return;
    setState(() {
      retryReply = false;
      received = false;
      interrupted = false;
      proposal = null;
      notice = message;
    });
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
              _run(() => _exit(() => widget.leave(true)));
            } else if (error == ReplyFailure.refused) {
              _failedReply();
            } else {
              _interrupt();
            }
          },
          onDone: _interrupt,
        );
  }

  void _arm() {
    timeout?.cancel();
    timeout = Timer(const Duration(seconds: 60), () {
      if (received && sent == null && waiting) {
        _failedReply();
      } else {
        _interrupt();
      }
    });
  }

  void _failedReply() {
    retryReply = true;
    _interrupt(
      'Your tutor hasn’t replied. Check your connection or model key, then try again.',
    );
  }

  Future<void> _reconnect() async {
    if (retryReply && thread != null) {
      await _stop();
      if (!active) return;
      await widget.lessons.retryReply(thread!, home: true);
      if (!active) return;
    }
    await _open();
  }

  void _interrupt([String? message]) {
    if (!active) return;
    timeout?.cancel();
    setState(() {
      interrupted = true;
      notice =
          message ?? 'Updates stopped. Reconnect to check the conversation.';
    });
  }

  void _snapshot(List<Turn> rows) {
    if (!active) return;
    setState(() {
      turns = rows;
      if (sent case final pending?) {
        if (rows.any(
          (t) =>
              t.speaker == Speaker.learner &&
              t.order > pending.after &&
              t.text == pending.text,
        )) {
          if (draft.text.trim() == pending.text) draft.clear();
          sent = null;
          notice = null;
        } else if (!received) {
          notice =
              'Message not found. Check the conversation before sending again.';
          sent = null;
        }
      }
      received = true;
      timeout?.cancel();
      if (waiting) {
        _arm();
      } else if (retryReply) {
        retryReply = interrupted = false;
        notice = null;
      }
    });
  }

  void _send(String value) {
    final text = value.trim();
    if (busy || waiting || interrupted || text.isEmpty) return;
    FocusScope.of(context).unfocus();
    draft.text = text;
    sent = (after: turns.last.order, text: text);
    notice = null;
    _arm();
    _run(() async {
      try {
        await widget.lessons.sendHome(thread!, text);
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
    } on LessonRejection {
      visit.pending = null;
      await widget.save(visit);
      rethrow;
    }
    await _enter((threadId: id, provider: visit.provider, tutorFirst: true));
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
  Widget build(BuildContext context) {
    if (library) {
      return LibraryScreen(
        auth: widget.auth,
        provider: visit.provider,
        enter: _enter,
        back: () => setState(() => library = false),
        onExpired: () => _run(() => _exit(() => widget.leave(true))),
      );
    }
    if (memory) {
      return MemoryScreen(
        auth: widget.auth,
        now: widget.now,
        back: () => setState(() => memory = false),
        onExpired: () => _run(() => _exit(() => widget.leave(true))),
      );
    }
    if (history case final current?) {
      return LessonHistory(
        lessons: current.rows.values.toList(),
        back: savingLesson ? null : () => setState(() => history = null),
        resume: busy ? null : _continueLesson,
        loading: busy,
        error: current.error,
        more: !busy && (current.cursor != null || current.error != null)
            ? () => _loadHistory(current)
            : null,
      );
    }
    final pending = visit.pending != null;
    final shown = proposal?.id;
    final manualOnly = proposal != null && shown == null;
    final ready = !busy && !waiting && !interrupted && !pending;
    return HomeStage(
      payment: paymentLabel(visit.provider),
      turns: turns,
      draft: draft,
      proposal: pending ? null : proposal,
      send: ready ? _send : null,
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
      notice: busy && pending
          ? 'Checking lesson…'
          : notice ??
                (waiting
                    ? (turns.lastOrNull?.streaming == true
                              ? turns.last.activity
                              : null) ??
                          'Tutor is writing…'
                    : null),
      retryStart: pending,
      retryReply: retryReply,
      retry: !busy && interrupted
          ? () => _run(pending ? _start : _reconnect)
          : null,
      manual: !busy && (interrupted || manualOnly) && !pending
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
      connections: busy
          ? null
          : () => _run(() => _exit(() => widget.leave(false))),
    );
  }
}

class _History {
  final rows = <String, RecentLesson>{};
  final cursors = <String>{};
  String? cursor, error;
}
