import 'dart:async';

import 'package:learner_ui/connection.dart';
import 'package:learner_ui/lesson.dart';
import 'package:material_ui/material_ui.dart';

import 'auth.dart';
import 'lessons.dart';

/// One authenticated lesson. Supply a threadId to resume without starting one.
class LessonSession extends StatefulWidget {
  const LessonSession({
    super.key,
    required this.lessons,
    required this.provider,
    required this.onLeave,
    required this.onStarted,
    this.threadId,
    this.openingTopic,
    this.tutorFirst = false,
  }) : assert(threadId == null || openingTopic == null);

  final Future<void> Function(String threadId) onStarted;
  final Lessons lessons;
  final String provider;
  final String? threadId;

  /// A confirmed topic pre-fills the request. Only Send starts the lesson.
  final String? openingTopic;
  final bool tutorFirst;
  final void Function({required bool expired, String? rejectedDraft}) onLeave;

  @override
  State<LessonSession> createState() => _LessonSessionState();
}

class _LessonSessionState extends State<LessonSession> {
  late final draft = TextEditingController(text: widget.openingTopic);
  late String? thread = widget.threadId;
  StreamSubscription<List<Turn>>? feed;
  Future<void>? write;
  Timer? timeout;
  List<Exchange> exchanges = [];
  String? activity;
  LessonPhase phase = LessonPhase.ready;
  String? notice;
  late final AppLifecycleListener lifecycle;
  bool hidden = false;
  bool closing = false;
  bool expired = false;
  bool get active => mounted && !closing;

  // Match a new learner row, even when two answers have identical text.
  ({int after, String text})? pending;
  bool uncertain = false;
  bool retryReply = false;

  @override
  void initState() {
    super.initState();
    lifecycle = AppLifecycleListener(
      onHide: () => hidden = true,
      onResume: _resume,
    );
    if (thread != null) _watch();
  }

  Future<void> _resume() async {
    if (!hidden) return;
    hidden = false;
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
    feed?.cancel();
    draft.dispose();
    super.dispose();
  }

  Future<void> _leave({bool sessionExpired = false}) async {
    expired |= sessionExpired;
    if (!active) return;
    setState(() => closing = true);
    timeout?.cancel();
    // A late 401 can clear storage. Retire both JWT users before sign-in.
    await feed?.cancel();
    await write;
    if (mounted) {
      widget.onLeave(
        expired: expired,
        rejectedDraft:
            !expired &&
                phase == LessonPhase.blocked &&
                draft.text.trim().isNotEmpty
            ? draft.text
            : null,
      );
    }
  }

  void _send() {
    final text = draft.text.trim();
    if (!active ||
        write != null ||
        phase != LessonPhase.ready ||
        text.isEmpty) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      notice = null;
      phase = LessonPhase.sending;
    });
    write = _submit(text).whenComplete(() {
      write = null;
      if (active) setState(() {});
    });
  }

  Future<void> _submit(String text) async {
    try {
      thread ??= await widget.lessons.start(widget.provider);
      if (!active) return;
      if (feed == null) {
        await widget.onStarted(thread!);
        if (!active) return;
      }
      uncertain = false;
      pending = (after: exchanges.lastOrNull?.order ?? -1, text: text);
      await widget.lessons.send(thread!, text);
      if (!active) return;
      if (feed == null) {
        await _watch();
      } else if (pending != null && phase != LessonPhase.interrupted) {
        _waitForReply();
      }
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

  Future<void> _watch() async {
    retryReply = false;
    timeout?.cancel();
    setState(() {
      phase = LessonPhase.connecting;
      notice = null;
    });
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
            } else if (error == ReplyFailure.refused) {
              _failedReply();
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
      notice =
          'Updates stopped. Reconnect to check the reply without sending again.';
    });
  }

  void _failedReply() {
    if (!active) return;
    timeout?.cancel();
    setState(() {
      phase = LessonPhase.interrupted;
      retryReply = true;
      notice =
          'Your tutor hasn’t replied. Reconnect to try again without sending another message.';
    });
  }

  void _waitForReply() {
    timeout?.cancel();
    setState(() => phase = LessonPhase.writing);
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
    final rows = <Exchange>[];
    for (final turn in turns) {
      if (turn.speaker == Speaker.learner) {
        rows.add((
          order: turn.order,
          request: turn.text,
          reply: '',
          question: null,
        ));
      } else if (rows.isEmpty) {
        rows.add((
          order: turn.order,
          request: '',
          reply: turn.text,
          question: turn.question,
        ));
      } else {
        final last = rows.removeLast();
        rows.add((
          order: last.order,
          request: last.request,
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
    activity = turns.lastOrNull?.activity;
    notice = null;
    if (pending case final sent?) {
      if (rows.any((e) => e.order > sent.after && e.request == sent.text)) {
        // A delayed write can arrive after the draft became editable again.
        if (draft.text.trim() == sent.text) draft.clear();
        pending = null;
        uncertain = false;
      } else if (uncertain) {
        notice =
            'Your message hasn’t appeared. Check the lesson before sending again.';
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
  Widget build(BuildContext context) => closing
      ? const PopScope(
          canPop: false,
          child: Scaffold(body: Center(child: CircularProgressIndicator())),
        )
      : LessonStage(
          payment: paymentLabel(widget.provider),
          tutorFirst: widget.tutorFirst,
          exchanges: exchanges,
          activity: activity,
          phase: write != null ? LessonPhase.sending : phase,
          draft: draft,
          send: _send,
          reconnect: _reconnect,
          leave: _leave,
          notice: notice,
        );
}
